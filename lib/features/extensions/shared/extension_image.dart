import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:material_ui/material_ui.dart';

/// Loads an image using the headers declared by its owning extension.
///
/// The URL is fetched and decoded by Flutter. Rust only resolves the
/// extension's manifest rules for each URL, including redirect destinations.
class ExtensionImage extends StatelessWidget {
  const ExtensionImage({
    required this.extensionId,
    required this.url,
    this.headers,
    this.width,
    this.height,
    this.fit,
    this.errorBuilder,
    super.key,
  });

  final String extensionId;
  final String url;

  /// Optional per-image headers. They are dropped after leaving the original
  /// origin; manifest headers are resolved again for every redirect target.
  final Map<String, String>? headers;

  final double? width;
  final double? height;
  final BoxFit? fit;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: ExtensionImageProvider(
        extensionId: extensionId,
        url: url,
        headers: headers,
      ),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }
}

/// A cacheable image provider that resolves headers separately for each
/// redirect hop instead of forwarding the initial request's headers blindly.
@immutable
class ExtensionImageProvider extends ImageProvider<ExtensionImageProvider> {
  const ExtensionImageProvider({
    required this.extensionId,
    required this.url,
    this.headers,
    this.scale = 1,
  });

  static const int _maxRedirects = 5;
  static const int _maxImageBytes = 20 * 1024 * 1024;
  static const Duration _requestTimeout = Duration(seconds: 30);

  static final HttpClient _client = HttpClient()
    ..connectionTimeout = _requestTimeout;

  final String extensionId;
  final String url;
  final Map<String, String>? headers;
  final double scale;

  @override
  Future<ExtensionImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<ExtensionImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    ExtensionImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: key.scale,
      debugLabel: key.url,
    );
  }

  Future<ui.Codec> _loadAsync(
    ExtensionImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    final bytes = await _download(key);
    if (bytes.isEmpty) {
      throw const HttpException('The image response was empty.');
    }

    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  Future<Uint8List> _download(ExtensionImageProvider key) async {
    var current = Uri.parse(key.url);

    if (!_isHttpUrl(current)) {
      throw const FormatException(
        'Only HTTP and HTTPS image URLs are supported.',
      );
    }

    final initialOrigin = _origin(current);
    var leftInitialOrigin = false;

    for (var redirects = 0; redirects <= _maxRedirects; redirects++) {
      if (!_isHttpUrl(current)) {
        throw const FormatException(
          'The image redirect target is not HTTP or HTTPS.',
        );
      }

      final resolvedHeaders = ExtensionService.instance.resolveImageHeaders(
        extensionId: key.extensionId,
        imageUrl: current.toString(),
      );
      final requestHeaders = <String, String>{...resolvedHeaders};

      debugPrint('Image URL: $current');
      debugPrint('Resolved headers: $resolvedHeaders');

      leftInitialOrigin =
          leftInitialOrigin || _origin(current) != initialOrigin;
      if (!leftInitialOrigin && key.headers != null) {
        for (final entry in key.headers!.entries) {
          final name = entry.key.toLowerCase();
          if (!_isValidHeaderName(entry.key) ||
              _forbiddenHeaders.contains(name) ||
              entry.value.contains(RegExp(r'[\r\n]'))) {
            throw FormatException('Invalid image request header: ${entry.key}');
          }
          requestHeaders.removeWhere((key, _) => key.toLowerCase() == name);
          requestHeaders[entry.key] = entry.value;
        }
      }

      final request = await _client.getUrl(current).timeout(_requestTimeout);
      request.followRedirects = false;

      // NetworkImage applies its header map in insertion order using add().
      // FRB/Rust returns a HashMap, so restore the order used by the previous
      // Animein Image.network implementation before writing request headers.
      const preferredHeaderOrder = [
        'accept',
        'accept-language',
        'host',
        'referer',
        'user-agent',
      ];
      final orderedHeaders = <MapEntry<String, String>>[];
      for (final name in preferredHeaderOrder) {
        for (final entry in requestHeaders.entries) {
          if (entry.key.toLowerCase() == name) {
            orderedHeaders.add(entry);
            break;
          }
        }
      }
      final remainingHeaders = requestHeaders.entries
          .where(
            (entry) => !preferredHeaderOrder.contains(entry.key.toLowerCase()),
          )
          .toList()
        ..sort(
          (a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()),
        );
      orderedHeaders.addAll(remainingHeaders);

      for (final entry in orderedHeaders) {
        // HttpClient supplies its own Dart User-Agent by default. Replace it
        // rather than appending the manifest value, otherwise both values are
        // sent and some servers/WAFs reject the request.
        if (entry.key.toLowerCase() == 'user-agent') {
          request.headers.set(entry.key, entry.value);
        } else {
          // Keep NetworkImage's add() behavior for the remaining manifest
          // headers, including explicit Host overrides.
          request.headers.add(entry.key, entry.value);
        }
      }

      if (kDebugMode) {
        final outgoingHeaders = <String, String>{};
        request.headers.forEach((name, values) {
          outgoingHeaders[name] = values.join(', ');
        });
        debugPrint('Outgoing image request headers: $outgoingHeaders');
      }

      final response = await request.close().timeout(_requestTimeout);
      final status = response.statusCode;

      if (status == HttpStatus.movedPermanently ||
          status == HttpStatus.found ||
          status == HttpStatus.seeOther ||
          status == HttpStatus.temporaryRedirect ||
          status == HttpStatus.permanentRedirect) {
        if (redirects == _maxRedirects) {
          await response.drain<void>();
          throw const HttpException('The image exceeded the redirect limit.');
        }

        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        if (location == null || location.isEmpty) {
          throw const HttpException(
            'The image redirect did not include a Location header.',
          );
        }

        final next = current.resolve(location);
        if (current.scheme == 'https' && next.scheme == 'http') {
          throw const HttpException(
            'HTTPS to HTTP image redirects are not allowed.',
          );
        }

        current = next;
        continue;
      }

      if (status < 200 || status >= 300) {
        if (kDebugMode) {
          final diagnosticHeaders = <String, String>{};
          response.headers.forEach((name, values) {
            if (const {
              'server',
              'content-type',
              'content-length',
              'content-encoding',
              'location',
              'via',
              'cf-ray',
              'x-cache',
              'x-served-by',
            }.contains(name.toLowerCase())) {
              diagnosticHeaders[name] = values.join(', ');
            }
          });
          debugPrint('Image response headers: $diagnosticHeaders');
        }

        final bodyPrefix = BytesBuilder(copy: false);
        await for (final chunk in response.timeout(_requestTimeout)) {
          final remaining = 512 - bodyPrefix.length;
          if (remaining <= 0) break;
          bodyPrefix.add(chunk.take(remaining).toList());
          if (bodyPrefix.length >= 512) break;
        }
        if (kDebugMode && bodyPrefix.length > 0) {
          debugPrint(
            'Image error response body: ${String.fromCharCodes(bodyPrefix.takeBytes())}',
          );
        }
        throw HttpException('Image request failed with HTTP $status.');
      }

      final contentLength = response.contentLength;
      if (contentLength > _maxImageBytes) {
        await response.drain<void>();
        throw const HttpException('The image exceeded the size limit.');
      }

      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(_requestTimeout)) {
        if (chunk.length > _maxImageBytes - builder.length) {
          throw const HttpException('The image exceeded the size limit.');
        }
        builder.add(chunk);
      }
      return builder.takeBytes();
    }

    throw const HttpException('The image exceeded the redirect limit.');
  }

  static const Set<String> _forbiddenHeaders = {
    'connection',
    'content-length',
    'expect',
    'keep-alive',
    'proxy-authorization',
    'proxy-connection',
    'te',
    'trailer',
    'transfer-encoding',
    'upgrade',
  };

  static final RegExp _headerNamePattern = RegExp(
    r"^[!#$%&'*+.^_`|~0-9A-Za-z-]+$",
  );

  static bool _isValidHeaderName(String name) =>
      _headerNamePattern.hasMatch(name);

  static bool _isHttpUrl(Uri uri) =>
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;

  static String _origin(Uri uri) {
    final port = uri.hasPort
        ? uri.port
        : uri.scheme == 'https'
        ? 443
        : 80;
    return '${uri.scheme}://${uri.host}:$port';
  }

  @override
  bool operator ==(Object other) =>
      other is ExtensionImageProvider &&
      other.extensionId == extensionId &&
      other.url == url &&
      other.scale == scale &&
      mapEquals(other.headers, headers);

  @override
  int get hashCode => Object.hash(
    extensionId,
    url,
    scale,
    Object.hashAllUnordered(
      (headers ?? const <String, String>{}).entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
  );
}
