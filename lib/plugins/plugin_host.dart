import 'dart:async';
import 'dart:convert';

import 'plugin_html.dart';

/// Carries one `http` request (JSON text) to wherever the real HTTP client
/// lives and returns the JSON text reply. See `HttpApi.handle`.
typedef HttpTransport = Future<String> Function(String requestJson);

/// The complete, explicit surface that plugins can call back into.
///
/// API v1 exposes:
/// * `host.log(message)`;
/// * `http` (only when an [HttpTransport] is provided): `http.get`,
///   `http.post`, `http.request`, all returning Promises;
/// * `HTML` (only when an [HtmlApi] is provided): `HTML.parse(source)`.
///
/// There is no filesystem, timer or native access, and the network is only
/// reachable through the policy-enforcing [HttpTransport]. Adding a capability
/// means adding it here, on purpose.
class PluginHost {
  PluginHost({void Function(String message)? onLog, this.http, this.html})
      : _onLog = onLog;

  static const int maxLogMessages = 100;
  static const int maxLogLength = 500;

  final void Function(String message)? _onLog;
  final HttpTransport? http;
  final HtmlApi? html;
  int _logCount = 0;

  /// Names of the functions exposed to JS as `host.<name>`. Names must be
  /// plain identifiers.
  Map<String, void Function(Object? argument)> get functions => {
        'log': _log,
      };

  /// Request/response channels behind the `http` and `HTML` globals, keyed by
  /// global name. Handlers take the request (JSON text or already decoded) and
  /// return JSON text; they must not throw.
  Map<String, FutureOr<String> Function(Object? argument)> get apis {
    final transport = http;
    final htmlApi = html;
    return {
      if (transport != null)
        'http': (Object? a) => transport(a is String ? a : jsonEncode(a)),
      if (htmlApi != null) 'html': (Object? a) => htmlApi.handle(a),
    };
  }

  void _log(Object? argument) {
    if (_logCount >= maxLogMessages) return;
    _logCount++;
    var text = argument?.toString() ?? '';
    if (text.length > maxLogLength) text = text.substring(0, maxLogLength);
    _onLog?.call(text);
  }
}
