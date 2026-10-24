import 'dart:async';
import 'dart:convert';
import 'dart:io' show InternetAddress;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/plugins/plugin_http.dart';

/// Scripted network: records every request that reaches the "wire".
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions options, String body)
      respond;
  final List<RequestOptions> requests = [];
  final List<String> bodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    var body = '';
    if (requestStream != null) {
      final chunks = await requestStream.toList();
      body = utf8.decode([for (final c in chunks) ...c]);
    }
    bodies.add(body);
    final response = Future.sync(() => respond(options, body));
    if (cancelFuture == null) return response;
    return Future.any([
      response,
      cancelFuture.then<ResponseBody>(
        (_) => throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'cancelled',
        ),
      ),
    ]);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody text(
  String body, {
  int status = 200,
  Map<String, List<String>> headers = const {},
}) =>
    ResponseBody.fromString(body, status, headers: headers);

ResponseBody redirect(String to, {int status = 302}) =>
    text('', status: status, headers: {'location': [to]});

const _public = '93.184.216.34';

Future<List<InternetAddress>> publicResolver(String host) async => [
      InternetAddress(host == 'evil.example' ? '10.0.0.5' : _public),
    ];

({HttpApi api, FakeAdapter adapter}) setup(
  FutureOr<ResponseBody> Function(RequestOptions, String) respond, {
  HttpLimits limits = const HttpLimits(),
}) {
  final adapter = FakeAdapter(respond);
  final dio = Dio()..httpClientAdapter = adapter;
  return (
    api: HttpApi(dio: dio, limits: limits, resolver: publicResolver),
    adapter: adapter,
  );
}

Future<Map<String, Object?>> call(HttpApi api, Map<String, Object?> request) async =>
    jsonDecode(await api.handle(jsonEncode(request))) as Map<String, Object?>;

Map<String, Object?> response(Map<String, Object?> envelope) {
  expect(envelope['ok'], true, reason: '$envelope');
  return envelope['response']! as Map<String, Object?>;
}

String errorCode(Map<String, Object?> envelope) {
  expect(envelope['ok'], false, reason: '$envelope');
  return (envelope['error']! as Map)['code']! as String;
}

void main() {
  group('responses', () {
    test('GET returns status, headers, final url and decoded body', () async {
      final t = setup((o, b) => text(
            'héllo',
            status: 200,
            headers: {
              'Content-Type': ['text/plain'],
              'X-Multi': ['a', 'b'],
            },
          ));
      final r = response(await call(t.api, {'url': 'https://site.example/x'}));
      expect(r['status'], 200);
      expect(r['body'], 'héllo');
      expect(r['url'], 'https://site.example/x');
      final headers = r['headers']! as Map;
      expect(headers['content-type'], contains('text/plain'));
      expect(headers['x-multi'], 'a, b');
      expect(t.adapter.requests.single.method, 'GET');
    });

    test('4xx/5xx statuses are returned, not errors', () async {
      final t = setup((o, b) => text('nope', status: 404));
      final r = response(await call(t.api, {'url': 'https://site.example/'}));
      expect(r['status'], 404);
    });

    test('HEAD returns no body', () async {
      final t = setup((o, b) => text('ignored'));
      final r = response(await call(
        t.api,
        {'method': 'head', 'url': 'https://site.example/'},
      ));
      expect(r['body'], '');
      expect(t.adapter.requests.single.method, 'HEAD');
    });
  });

  group('request building', () {
    test('query is merged with the URL query, repeated keys kept', () async {
      final t = setup((o, b) => text('ok'));
      await call(t.api, {
        'url': 'https://site.example/s?a=1&tag=x',
        'query': {
          'page': 2,
          'q': 'one piece',
          'tag': ['y', 'z'],
          'skip': null,
        },
      });
      final uri = t.adapter.requests.single.uri;
      expect(uri.queryParametersAll['a'], ['1']);
      expect(uri.queryParametersAll['page'], ['2']);
      expect(uri.queryParametersAll['q'], ['one piece']);
      expect(uri.queryParametersAll['tag'], ['y', 'z']);
      expect(uri.queryParameters.containsKey('skip'), false);
    });

    test('an existing query string is left untouched without "query"', () async {
      final t = setup((o, b) => text('ok'));
      await call(t.api, {'url': 'https://site.example/s?q=a+b%20c#frag'});
      expect(t.adapter.requests.single.uri.query, 'q=a+b%20c');
    });

    test('custom headers are forwarded, names are case-insensitive', () async {
      final t = setup((o, b) => text('ok'));
      await call(t.api, {
        'url': 'https://site.example/',
        'headers': {'User-Agent': 'KyouNime', 'X-Count': 3},
      });
      final h = t.adapter.requests.single.headers;
      expect(h['user-agent'], 'KyouNime');
      expect(h['x-count'], '3');
    });

    test('POST with a string body is sent as-is', () async {
      final t = setup((o, b) => text('ok'));
      await call(t.api, {
        'method': 'POST',
        'url': 'https://site.example/',
        'body': 'a=1&b=2',
        'headers': {'Content-Type': 'application/x-www-form-urlencoded'},
      });
      expect(t.adapter.bodies.single, 'a=1&b=2');
      expect(t.adapter.requests.single.contentType,
          startsWith('application/x-www-form-urlencoded'));
    });

    test('POST json is serialized with a JSON content type', () async {
      final t = setup((o, b) => text('ok'));
      await call(t.api, {
        'method': 'POST',
        'url': 'https://site.example/',
        'json': {'a': 1, 'b': ['x']},
      });
      expect(jsonDecode(t.adapter.bodies.single), {'a': 1, 'b': ['x']});
      expect(t.adapter.requests.single.contentType, startsWith('application/json'));
    });

    test('POST form is url-encoded', () async {
      final t = setup((o, b) => text('ok'));
      await call(t.api, {
        'method': 'POST',
        'url': 'https://site.example/',
        'form': {'q': 'one piece', 'n': 2},
      });
      expect(Uri.splitQueryString(t.adapter.bodies.single),
          {'q': 'one piece', 'n': '2'});
      expect(t.adapter.requests.single.contentType,
          startsWith('application/x-www-form-urlencoded'));
    });
  });

  group('input validation', () {
    final cases = <String, Map<String, Object?>>{
      'method not allowed': {'method': 'TRACE', 'url': 'https://site.example/'},
      'relative url': {'url': '/relative'},
      'missing url': {'method': 'GET'},
      'GET with body': {'url': 'https://site.example/', 'body': 'x'},
      'body and json': {
        'method': 'POST',
        'url': 'https://site.example/',
        'body': 'x',
        'json': {},
      },
      'host header': {
        'url': 'https://site.example/',
        'headers': {'Host': 'other.example'},
      },
      'content-length header': {
        'url': 'https://site.example/',
        'headers': {'content-length': '1'},
      },
      'proxy header': {
        'url': 'https://site.example/',
        'headers': {'Proxy-Authorization': 'x'},
      },
      'header injection': {
        'url': 'https://site.example/',
        'headers': {'X-A': 'b\r\nX-Evil: 1'},
      },
      'bad header name': {
        'url': 'https://site.example/',
        'headers': {'bad name': 'x'},
      },
      'object header value': {
        'url': 'https://site.example/',
        'headers': {'x': {'a': 1}},
      },
      'object query value': {
        'url': 'https://site.example/',
        'query': {'x': {'a': 1}},
      },
    };
    for (final entry in cases.entries) {
      test('rejects ${entry.key}', () async {
        final t = setup((o, b) => text('ok'));
        expect(errorCode(await call(t.api, entry.value)), 'invalid_request');
        expect(t.adapter.requests, isEmpty);
      });
    }

    test('rejects text that is not JSON', () async {
      final t = setup((o, b) => text('ok'));
      expect(jsonDecode(await t.api.handle('nope'))['error']['code'],
          'invalid_request');
    });

    test('rejects a request body over the limit', () async {
      final t = setup((o, b) => text('ok'),
          limits: const HttpLimits(maxRequestBodyBytes: 10));
      final r = await call(t.api, {
        'method': 'POST',
        'url': 'https://site.example/',
        'body': 'x' * 11,
      });
      expect(errorCode(r), 'too_large');
      expect(t.adapter.requests, isEmpty);
    });
  });

  group('SSRF policy', () {
    const blocked = [
      'http://localhost/',
      'http://api.localhost/',
      'http://127.0.0.1/',
      'http://127.1.2.3:8080/',
      'http://0.0.0.0/',
      'http://10.1.2.3/',
      'http://172.16.0.1/',
      'http://192.168.0.1/',
      'http://100.64.0.1/',
      'http://169.254.169.254/latest/meta-data/',
      'http://[::1]/',
      'http://[::]/',
      'http://[::ffff:127.0.0.1]/',
      'http://[::ffff:a00:1]/',
      'http://[fe80::1]/',
      'http://[fd00::1]/',
      'http://[64:ff9b::7f00:1]/',
      'http://intranet/',
      'http://printer.local/',
      'http://db.internal/',
      'http://evil.example/', // resolves to 10.0.0.5 in these tests
      'ftp://site.example/',
      'file:///etc/passwd',
      'http://user:pass@site.example/',
    ];
    for (final url in blocked) {
      test('blocks $url', () async {
        final t = setup((o, b) => text('should never be fetched'));
        expect(errorCode(await call(t.api, {'url': url})), 'blocked');
        expect(t.adapter.requests, isEmpty);
      });
    }

    test('allows public addresses and names', () async {
      final t = setup((o, b) => text('ok'));
      for (final url in [
        'https://site.example/',
        'http://93.184.216.34/',
        'http://[2606:4700:4700::1111]/',
        'http://172.32.0.1/',
      ]) {
        expect(response(await call(t.api, {'url': url}))['status'], 200,
            reason: url);
      }
    });

    test('a failing DNS lookup is a network error', () async {
      final adapter = FakeAdapter((o, b) => text('ok'));
      final api = HttpApi(
        dio: Dio()..httpClientAdapter = adapter,
        resolver: (host) async => throw Exception('NXDOMAIN'),
      );
      expect(errorCode(await call(api, {'url': 'https://nx.example/'})),
          'network');
    });

    test('isBlockedAddress covers the range boundaries', () {
      bool blockedIp(String ip) =>
          HttpApi.isBlockedAddress(InternetAddress(ip));
      expect(blockedIp('172.16.0.0'), true);
      expect(blockedIp('172.31.255.255'), true);
      expect(blockedIp('172.15.255.255'), false);
      expect(blockedIp('172.32.0.0'), false);
      expect(blockedIp('100.127.255.255'), true);
      expect(blockedIp('100.128.0.0'), false);
      expect(blockedIp('198.18.0.1'), true);
      expect(blockedIp('198.20.0.1'), false);
      expect(blockedIp('224.0.0.1'), true);
      expect(blockedIp('255.255.255.255'), true);
      expect(blockedIp('8.8.8.8'), false);
      expect(blockedIp('2002:7f00:1::1'), true); // 6to4 of 127.0.0.1
      expect(blockedIp('2001:4860:4860::8888'), false);
    });
  });

  group('redirects', () {
    test('are followed and the final url is reported', () async {
      final t = setup((o, b) => o.uri.path == '/a'
          ? redirect('/b')
          : text('done ${o.uri.path}'));
      final r = response(await call(t.api, {'url': 'https://site.example/a'}));
      expect(r['body'], 'done /b');
      expect(r['url'], 'https://site.example/b');
      expect(t.adapter.requests.length, 2);
    });

    test('every hop is checked: redirect to a private address is blocked',
        () async {
      final t = setup((o, b) => redirect('http://169.254.169.254/latest'));
      expect(errorCode(await call(t.api, {'url': 'https://site.example/'})),
          'blocked');
      expect(t.adapter.requests.length, 1);
    });

    test('too many redirects', () async {
      final t = setup((o, b) => redirect('/loop'),
          limits: const HttpLimits(maxRedirects: 3));
      expect(errorCode(await call(t.api, {'url': 'https://site.example/'})),
          'too_many_redirects');
      expect(t.adapter.requests.length, 4);
    });

    test('302 after POST becomes GET without body; 307 keeps both', () async {
      final t = setup((o, b) => o.uri.path == '/post302'
          ? redirect('/next', status: 302)
          : o.uri.path == '/post307'
              ? redirect('/next', status: 307)
              : text('ok'));
      await call(t.api, {
        'method': 'POST',
        'url': 'https://site.example/post302',
        'body': 'x',
      });
      expect(t.adapter.requests.last.method, 'GET');
      expect(t.adapter.bodies.last, '');

      await call(t.api, {
        'method': 'POST',
        'url': 'https://site.example/post307',
        'body': 'x',
      });
      expect(t.adapter.requests.last.method, 'POST');
      expect(t.adapter.bodies.last, 'x');
    });

    test('authorization and cookie are dropped on a cross-host redirect',
        () async {
      final t = setup((o, b) => o.uri.host == 'site.example'
          ? redirect('https://other.example/')
          : text('ok'));
      await call(t.api, {
        'url': 'https://site.example/',
        'headers': {'Authorization': 'Bearer secret', 'Cookie': 'a=b', 'X-Keep': '1'},
      });
      final last = t.adapter.requests.last;
      expect(last.uri.host, 'other.example');
      expect(last.headers.containsKey('authorization'), false);
      expect(last.headers.containsKey('cookie'), false);
      expect(last.headers['x-keep'], '1');
    });
  });

  group('limits', () {
    test('streamed response over the limit is cut off', () async {
      final t = setup(
        (o, b) => ResponseBody(
          Stream.fromIterable([Uint8List(8), Uint8List(8), Uint8List(8)]),
          200,
        ),
        limits: const HttpLimits(maxResponseBytes: 16),
      );
      expect(errorCode(await call(t.api, {'url': 'https://site.example/'})),
          'too_large');
    });

    test('declared content-length over the limit is rejected up front',
        () async {
      final t = setup(
        (o, b) => text('x', headers: {'content-length': ['999999']}),
        limits: const HttpLimits(maxResponseBytes: 1024),
      );
      expect(errorCode(await call(t.api, {'url': 'https://site.example/'})),
          'too_large');
    });

    test('total response bytes per run are capped', () async {
      final t = setup((o, b) => text('x' * 10),
          limits: const HttpLimits(maxTotalResponseBytes: 25));
      expect(response(await call(t.api, {'url': 'https://site.example/1'}))['status'], 200);
      expect(response(await call(t.api, {'url': 'https://site.example/2'}))['status'], 200);
      expect(errorCode(await call(t.api, {'url': 'https://site.example/3'})), 'limit');
    });

    test('request count per run is capped', () async {
      final t = setup((o, b) => text('ok'),
          limits: const HttpLimits(maxRequests: 2));
      await call(t.api, {'url': 'https://site.example/1'});
      await call(t.api, {'url': 'https://site.example/2'});
      expect(errorCode(await call(t.api, {'url': 'https://site.example/3'})), 'limit');
      expect(t.adapter.requests.length, 2);
    });

    test('concurrency is bounded and queued requests still complete', () async {
      var running = 0;
      var peak = 0;
      final t = setup((o, b) async {
        running++;
        peak = math.max(peak, running);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        running--;
        return text('ok');
      }, limits: const HttpLimits(maxConcurrent: 2));
      final results = await Future.wait([
        for (var i = 0; i < 6; i++) call(t.api, {'url': 'https://site.example/$i'}),
      ]);
      expect(results.every((r) => r['ok'] == true), true);
      expect(peak, lessThanOrEqualTo(2));
    });
  });

  group('failures', () {
    test('timeout', () async {
      final t = setup((o, b) => Completer<ResponseBody>().future);
      final r = await call(
        t.api,
        {'url': 'https://site.example/', 'timeoutMs': 50},
      );
      expect(errorCode(r), 'timeout');
    });

    test('network errors become a generic error, without internals', () async {
      final t = setup((o, b) => throw DioException.connectionError(
            requestOptions: o,
            reason: 'Connection refused (10.0.0.9:5432)',
          ));
      final r = await call(t.api, {'url': 'https://site.example/'});
      expect(errorCode(r), 'network');
      expect(jsonEncode(r), isNot(contains('10.0.0.9')));
    });

    test('close() cancels requests in flight and rejects new ones', () async {
      final t = setup((o, b) => Completer<ResponseBody>().future);
      final pending = call(t.api, {'url': 'https://site.example/'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      t.api.close();
      expect(errorCode(await pending), 'cancelled');
      expect(errorCode(await call(t.api, {'url': 'https://site.example/'})),
          'cancelled');
    });

    test('handle never throws, whatever it is given', () async {
      final t = setup((o, b) => text('ok'));
      for (final input in ['', 'null', '[]', '"x"', '{"url":5}', '{"method":5}']) {
        final decoded = jsonDecode(await t.api.handle(input)) as Map;
        expect(decoded['ok'], false, reason: input);
      }
    });
  });
}
