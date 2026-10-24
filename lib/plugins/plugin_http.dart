import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io' show InternetAddress, InternetAddressType;
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef HostResolver = Future<List<InternetAddress>> Function(String host);

/// Per-run limits for the `http` API.
class HttpLimits {
  const HttpLimits({
    this.maxRequests = 30,
    this.maxConcurrent = 4,
    this.maxRedirects = 5,
    this.maxRequestBodyBytes = 256 * 1024,
    this.maxResponseBytes = 2 * 1024 * 1024,
    this.maxTotalResponseBytes = 16 * 1024 * 1024,
    this.maxHeaders = 32,
    this.defaultTimeoutMs = 15000,
    this.maxTimeoutMs = 30000,
  });

  final int maxRequests;
  final int maxConcurrent;
  final int maxRedirects;
  final int maxRequestBodyBytes;
  final int maxResponseBytes;
  final int maxTotalResponseBytes;
  final int maxHeaders;
  final int defaultTimeoutMs;
  final int maxTimeoutMs;
}

class _HttpError implements Exception {
  const _HttpError(this.code, this.message);
  final String code;
  final String message;
}

class _Request {
  _Request(this.method, this.uri, this.headers, this.body, this.timeout);
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;
  final Duration timeout;
}

/// The host side of the plugin `http` global.
///
/// One instance serves ONE plugin run (it owns that run's request budget and
/// in-flight requests); create a fresh one per run and call [close] afterwards.
/// It runs on the main isolate, outside the plugin sandbox, so the policy below
/// cannot be bypassed from JavaScript.
///
/// Wire format: [handle] takes the request as JSON text and ALWAYS returns JSON
/// text, either `{"ok":true,"response":{...}}` or
/// `{"ok":false,"error":{"code":...,"message":...}}`. It never throws.
///
/// Policy for untrusted plugins:
/// * http/https only, absolute URLs, no credentials in the URL;
/// * loopback, private, link-local, CGNAT, multicast and reserved addresses are
///   blocked, both as literals and after DNS resolution (SSRF protection);
/// * redirects are followed manually (max [HttpLimits.maxRedirects]) and every
///   hop goes through the same checks;
/// * hop-by-hop / framing headers cannot be set; header names and values are
///   validated;
/// * request and response sizes, request count, concurrency and time are
///   bounded; response bodies are streamed and cut off at the limit.
///
/// Known limit: the address check resolves DNS before the connection, but the
/// HTTP client resolves again when it connects, so a malicious DNS server could
/// still rebind between the two lookups. Closing that fully needs a pinned-IP
/// connection in the HTTP adapter.
///
/// Use a DEDICATED [Dio] for plugins (no auth interceptors, no cookie jar, no
/// default headers carrying app credentials): everything configured on the Dio
/// is applied to plugin requests.
class HttpApi {
  HttpApi({
    required Dio dio,
    this.limits = const HttpLimits(),
    HostResolver? resolver,
  })  : _dio = dio,
        _resolver = resolver ?? _systemResolver;

  final HttpLimits limits;
  final Dio _dio;
  final HostResolver _resolver;

  static Future<List<InternetAddress>> _systemResolver(String host) =>
      InternetAddress.lookup(host);

  static const Set<String> _methods = {
    'GET',
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
    'HEAD',
  };
  static const Set<int> _redirectCodes = {301, 302, 303, 307, 308};
  static const Set<String> _forbiddenHeaders = {
    'host',
    'content-length',
    'connection',
    'keep-alive',
    'transfer-encoding',
    'upgrade',
    'te',
    'trailer',
    'expect',
    'accept-encoding',
  };
  static final RegExp _headerName = RegExp(r"^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$");

  bool _closed = false;
  int _requestCount = 0;
  int _totalBytes = 0;
  int _inFlight = 0;
  final Queue<Completer<void>> _waiters = Queue();
  final Set<CancelToken> _active = {};

  /// Cancels everything in flight and rejects further requests.
  void close() {
    _closed = true;
    for (final token in _active.toList()) {
      token.cancel('closed');
    }
    while (_waiters.isNotEmpty) {
      _waiters.removeFirst().completeError(
            const _HttpError('cancelled', 'The plugin run has ended.'),
          );
    }
  }

  static String errorJson(String code, String message) => jsonEncode({
        'ok': false,
        'error': {'code': code, 'message': message},
      });

  Future<String> handle(String requestJson) async {
    try {
      if (_closed) {
        throw const _HttpError('cancelled', 'The plugin run has ended.');
      }
      final response = await _execute(requestJson);
      return jsonEncode({'ok': true, 'response': response});
    } on _HttpError catch (e) {
      return errorJson(e.code, e.message);
    } on DioException catch (e) {
      final code = _dioCode(e);
      return errorJson(code, _messageFor(code));
    } catch (_) {
      return errorJson('network', 'The request failed.');
    }
  }

  // ---------------------------------------------------------------- requests

  Future<Map<String, Object?>> _execute(String requestJson) async {
    final req = _parseRequest(requestJson);
    if (_requestCount >= limits.maxRequests) {
      throw _HttpError(
        'limit',
        'Too many requests (limit ${limits.maxRequests} per run).',
      );
    }
    _requestCount++;

    await _acquire();
    final token = CancelToken();
    _active.add(token);
    try {
      return await _follow(req, token).timeout(
        req.timeout,
        onTimeout: () {
          token.cancel('timeout');
          throw const _HttpError('timeout', 'The request timed out.');
        },
      );
    } finally {
      _active.remove(token);
      _release();
    }
  }

  Future<Map<String, Object?>> _follow(_Request req, CancelToken token) async {
    var uri = req.uri;
    var method = req.method;
    var body = req.body;
    final headers = Map<String, String>.of(req.headers);

    for (var hop = 0;; hop++) {
      await _checkUri(uri);
      final res = await _dio.requestUri<ResponseBody>(
        uri,
        data: body,
        options: Options(
          method: method,
          headers: headers,
          responseType: ResponseType.stream,
          followRedirects: false,
          validateStatus: (_) => true,
          sendTimeout: req.timeout,
          receiveTimeout: req.timeout,
        ),
        cancelToken: token,
      );
      final status = res.statusCode ?? 0;
      final locations = res.headers['location'];
      final location =
          (locations == null || locations.isEmpty) ? null : locations.first;

      if (_redirectCodes.contains(status) && location != null) {
        await _discard(res.data);
        if (hop >= limits.maxRedirects) {
          throw const _HttpError(
            'too_many_redirects',
            'Too many redirects.',
          );
        }
        final Uri next;
        try {
          next = uri.resolve(location).removeFragment();
        } on FormatException {
          throw const _HttpError('invalid_request', 'Invalid redirect URL.');
        }
        if (status == 303 ||
            ((status == 301 || status == 302) && method == 'POST')) {
          if (method != 'HEAD') method = 'GET';
          body = null;
          headers.remove('content-type');
        }
        if (next.scheme != uri.scheme ||
            next.host.toLowerCase() != uri.host.toLowerCase() ||
            next.port != uri.port) {
          headers.remove('authorization');
          headers.remove('cookie');
        }
        uri = next;
        continue;
      }
      return _readResponse(res, uri, method);
    }
  }

  Future<Map<String, Object?>> _readResponse(
    Response<ResponseBody> res,
    Uri uri,
    String method,
  ) async {
    final data = res.data;
    var text = '';
    if (method != 'HEAD' && data != null) {
      final lengths = res.headers['content-length'];
      final declared = (lengths == null || lengths.isEmpty)
          ? null
          : int.tryParse(lengths.first);
      if (declared != null && declared > limits.maxResponseBytes) {
        await _discard(data);
        throw _tooLarge();
      }
      final bytes = BytesBuilder(copy: false);
      // Throwing inside `await for` cancels the subscription, which closes the
      // connection, so an oversized body is never fully downloaded.
      await for (final Uint8List chunk in data.stream) {
        bytes.add(chunk);
        if (bytes.length > limits.maxResponseBytes) throw _tooLarge();
      }
      _totalBytes += bytes.length;
      if (_totalBytes > limits.maxTotalResponseBytes) {
        throw const _HttpError(
          'limit',
          'Total response size limit for this run exceeded.',
        );
      }
      text = utf8.decode(bytes.takeBytes(), allowMalformed: true);
    } else {
      await _discard(data);
    }

    final headers = <String, String>{};
    res.headers.map.forEach((k, v) => headers[k.toLowerCase()] = v.join(', '));
    return {
      'status': res.statusCode ?? 0,
      'statusText': res.statusMessage ?? '',
      'url': uri.toString(),
      'headers': headers,
      'body': text,
    };
  }

  _HttpError _tooLarge() => _HttpError(
        'too_large',
        'Response is larger than ${limits.maxResponseBytes ~/ 1024} KiB.',
      );

  Future<void> _discard(ResponseBody? body) async {
    if (body == null) return;
    try {
      await body.stream.listen((_) {}).cancel();
    } catch (_) {}
  }

  // ----------------------------------------------------------------- parsing

  _Request _parseRequest(String requestJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(requestJson);
    } on FormatException {
      throw _bad('Request is not valid JSON.');
    }
    if (decoded is! Map) throw _bad('Request must be an object.');

    final rawMethod = decoded['method'] ?? 'GET';
    if (rawMethod is! String) throw _bad('"method" must be a string.');
    final method = rawMethod.toUpperCase();
    if (!_methods.contains(method)) {
      throw _bad('Method "$rawMethod" is not allowed.');
    }

    final rawUrl = decoded['url'];
    if (rawUrl is! String || rawUrl.isEmpty || rawUrl.length > 2048) {
      throw _bad('"url" must be a string of at most 2048 characters.');
    }
    var uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme) {
      throw _bad('"url" must be an absolute http(s) URL.');
    }
    uri = uri.removeFragment();

    final query = decoded['query'];
    if (query != null) {
      if (query is! Map) throw _bad('"query" must be an object.');
      if (query.isNotEmpty) {
        final all = <String, List<String>>{...uri.queryParametersAll};
        query.forEach((key, value) {
          final values = value is List ? value : [value];
          all[key.toString()] = [
            for (final v in values)
              if (v != null) _scalar(v, 'query value'),
          ];
        });
        uri = uri.replace(queryParameters: all);
      }
    }

    final headers = _parseHeaders(decoded['headers']);

    final hasBody = decoded['body'] != null;
    final hasJson = decoded['json'] != null;
    final hasForm = decoded['form'] != null;
    if ((hasBody ? 1 : 0) + (hasJson ? 1 : 0) + (hasForm ? 1 : 0) > 1) {
      throw _bad('Use only one of "body", "json" and "form".');
    }
    String? body;
    String? contentType;
    if (hasBody) {
      final b = decoded['body'];
      if (b is! String) throw _bad('"body" must be a string.');
      body = b;
      contentType = 'text/plain; charset=utf-8';
    } else if (hasJson) {
      try {
        body = jsonEncode(decoded['json']);
      } catch (_) {
        throw _bad('"json" could not be serialized.');
      }
      contentType = 'application/json';
    } else if (hasForm) {
      final f = decoded['form'];
      if (f is! Map) throw _bad('"form" must be an object.');
      body = Uri(queryParameters: {
        for (final e in f.entries)
          if (e.value != null) e.key.toString(): _scalar(e.value!, 'form value'),
      }).query;
      contentType = 'application/x-www-form-urlencoded';
    }
    if (body != null) {
      if (method == 'GET' || method == 'HEAD') {
        throw _bad('$method requests cannot have a body.');
      }
      if (utf8.encode(body).length > limits.maxRequestBodyBytes) {
        throw _HttpError(
          'too_large',
          'Request body is larger than '
              '${limits.maxRequestBodyBytes ~/ 1024} KiB.',
        );
      }
      if (contentType != null) headers.putIfAbsent('content-type', () => contentType!);
    }

    var timeoutMs = limits.defaultTimeoutMs;
    final t = decoded['timeoutMs'];
    if (t != null) {
      if (t is! num || t <= 0) throw _bad('"timeoutMs" must be positive.');
      timeoutMs = t.toInt().clamp(1, limits.maxTimeoutMs);
    }

    return _Request(method, uri, headers, body, Duration(milliseconds: timeoutMs));
  }

  Map<String, String> _parseHeaders(Object? raw) {
    final headers = <String, String>{};
    if (raw == null) return headers;
    if (raw is! Map) throw _bad('"headers" must be an object.');
    if (raw.length > limits.maxHeaders) {
      throw _bad('Too many headers (limit ${limits.maxHeaders}).');
    }
    raw.forEach((key, value) {
      final name = key.toString().toLowerCase();
      if (!_headerName.hasMatch(name) || name.length > 100) {
        throw _bad('Invalid header name "$key".');
      }
      if (_forbiddenHeaders.contains(name) || name.startsWith('proxy-')) {
        throw _bad('Header "$key" cannot be set by plugins.');
      }
      final v = _scalar(value, 'header value');
      if (v.length > 4096 || v.contains(RegExp(r'[\r\n\u0000]'))) {
        throw _bad('Invalid value for header "$key".');
      }
      headers[name] = v;
    });
    return headers;
  }

  String _scalar(Object value, String what) {
    if (value is String || value is num || value is bool) {
      return value.toString();
    }
    throw _bad('A $what must be a string, number or boolean.');
  }

  _HttpError _bad(String message) => _HttpError('invalid_request', message);

  // ------------------------------------------------------------------ policy

  Future<void> _checkUri(Uri uri) async {
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const _HttpError('blocked', 'Only http and https are allowed.');
    }
    if (uri.userInfo.isNotEmpty) {
      throw const _HttpError('blocked', 'Credentials in URLs are not allowed.');
    }
    final host = uri.host.toLowerCase();
    if (host.isEmpty || isBlockedHostName(host)) {
      throw const _HttpError('blocked', 'This host is not allowed.');
    }
    final literal = InternetAddress.tryParse(host);
    if (literal != null) {
      if (isBlockedAddress(literal)) {
        throw const _HttpError('blocked', 'This address is not allowed.');
      }
      return;
    }
    final List<InternetAddress> addresses;
    try {
      addresses = await _resolver(host).timeout(const Duration(seconds: 5));
    } catch (_) {
      throw const _HttpError('network', 'Could not resolve the host.');
    }
    if (addresses.isEmpty || addresses.any(isBlockedAddress)) {
      throw const _HttpError('blocked', 'This host is not allowed.');
    }
  }

  static bool isBlockedHostName(String host) {
    if (host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal') ||
        host.endsWith('.localdomain') ||
        host.endsWith('.home.arpa')) {
      return true;
    }
    // Public hosts always have a dot; single labels ("router", "intranet")
    // only make sense on a private network. IPv6 literals contain ':'.
    return !host.contains('.') && !host.contains(':');
  }

  static bool isBlockedAddress(InternetAddress address) {
    final b = address.rawAddress;
    if (address.type == InternetAddressType.IPv4) return _blockedV4(b);
    if (b.length != 16) return true;
    bool zeros(int from, int to) {
      for (var i = from; i < to; i++) {
        if (b[i] != 0) return false;
      }
      return true;
    }

    // IPv4-mapped (::ffff:a.b.c.d).
    if (zeros(0, 10) && b[10] == 0xff && b[11] == 0xff) {
      return _blockedV4(b.sublist(12));
    }
    // ::, ::1 and the deprecated IPv4-compatible ::a.b.c.d.
    if (zeros(0, 12)) return true;
    // NAT64 64:ff9b::/96 embeds an IPv4 address.
    if (b[0] == 0x00 && b[1] == 0x64 && b[2] == 0xff && b[3] == 0x9b && zeros(4, 12)) {
      return _blockedV4(b.sublist(12));
    }
    // 6to4 2002::/16 embeds an IPv4 address.
    if (b[0] == 0x20 && b[1] == 0x02) return _blockedV4(b.sublist(2, 6));
    if ((b[0] & 0xfe) == 0xfc) return true; // fc00::/7 unique local
    if (b[0] == 0xfe && (b[1] & 0xc0) != 0) return true; // fe80::/10, fec0::/10
    if (b[0] == 0xff) return true; // multicast
    return false;
  }

  static bool _blockedV4(List<int> b) {
    final a = b[0];
    final c = b[1];
    return a == 0 ||
        a == 10 ||
        a == 127 ||
        (a == 100 && (c & 0xc0) == 64) ||
        (a == 169 && c == 254) ||
        (a == 172 && (c & 0xf0) == 16) ||
        (a == 192 && c == 168) ||
        (a == 192 && c == 0 && b[2] == 0) ||
        (a == 198 && (c & 0xfe) == 18) ||
        a >= 224;
  }

  // ------------------------------------------------------------- concurrency

  Future<void> _acquire() async {
    if (_inFlight < limits.maxConcurrent) {
      _inFlight++;
      return;
    }
    final waiter = Completer<void>();
    _waiters.add(waiter);
    await waiter.future; // the releasing request hands its slot over
  }

  void _release() {
    if (_waiters.isNotEmpty) {
      _waiters.removeFirst().complete();
    } else {
      _inFlight--;
    }
  }

  // ------------------------------------------------------------------ errors

  static String _dioCode(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'timeout';
      case DioExceptionType.badCertificate:
        return 'tls';
      case DioExceptionType.cancel:
        return 'cancelled';
      default:
        return 'network';
    }
  }

  static String _messageFor(String code) {
    switch (code) {
      case 'timeout':
        return 'The request timed out.';
      case 'tls':
        return 'The server certificate could not be verified.';
      case 'cancelled':
        return 'The request was cancelled.';
      default:
        return 'Network error.';
    }
  }
}
