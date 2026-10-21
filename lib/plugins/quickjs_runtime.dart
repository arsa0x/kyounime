import 'package:flutter_qjs_next/flutter_qjs.dart';

import 'javascript_runtime.dart';
import 'models.dart';
import 'plugin_host.dart';

/// [JavaScriptRuntime] backed by `flutter_qjs_next` (QuickJS over dart:ffi).
///
/// APIs used (verified against flutter_qjs_next 1.5.2 source):
/// `getJavascriptRuntime(timeout:, memoryLimit:, stackSize:, webApis:)`,
/// `JsWebApis.none()`, `JavascriptRuntime.evaluate` / `evaluateJson` /
/// `setupBridge` / `dispose`, and `JsEvalResult.isError` / `stringResult`.
///
/// Engine behaviour: plain ECMAScript only. No console, timers, fetch or
/// module loader are installed (`JsWebApis.none()`), so ES `import`/`export`
/// are unsupported and plugins use `module.exports`.
class QuickJsPluginRuntime implements JavaScriptRuntime {
  QuickJsPluginRuntime(RuntimeLimits limits)
      : _runtime = getJavascriptRuntime(
          timeout: limits.timeoutMs,
          memoryLimit: limits.memoryLimitBytes,
          stackSize: limits.stackSizeBytes,
          webApis: const JsWebApis.none(),
        );

  final JavascriptRuntime _runtime;
  bool _disposed = false;

  static final RegExp _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
  static const String _asyncMarker = '__PLUGIN_ASYNC_NOT_SUPPORTED__';

  @override
  void installHost(PluginHost host) {
    final names = host.functions.keys.toList();
    for (final name in names) {
      assert(_identifier.hasMatch(name));
      final handler = host.functions[name]!;
      _runtime.setupBridge('host.$name', (dynamic args) => handler(args));
    }
    final list = names.map((n) => "'$n'").join(',');
    // Capture sendMessage in a closure, expose a frozen `host`, then remove
    // the raw bridge so scripts cannot reach other channels.
    final bootstrap = '''
(function (send) {
  var h = {};
  [$list].forEach(function (n) {
    h[n] = function (m) { send('host.' + n, String(m)); };
  });
  Object.defineProperty(globalThis, 'host', { value: Object.freeze(h) });
})(globalThis.sendMessage);
delete globalThis.sendMessage;
''';
    _evalChecked(bootstrap, '<host-bootstrap>');
  }

  @override
  void loadModule(String source, {required String sourceName}) {
    final wrapped = 'globalThis.__plugin = (function () {\n'
        'var module = { exports: {} }; var exports = module.exports;\n'
        '$source\n'
        ';return module.exports;\n'
        '})();';
    _evalChecked(wrapped, sourceName);
  }

  @override
  bool hasFunction(String name) {
    _checkIdentifier(name);
    try {
      final r = _runtime.evaluateJson(
        'globalThis.__plugin ? typeof globalThis.__plugin.$name : "undefined"',
      );
      return r == 'function';
    } catch (e) {
      throw _map(e);
    }
  }

  @override
  Object? callFunctionJson(String name) {
    _checkIdentifier(name);
    final code = '(function () {\n'
        '  var r = globalThis.__plugin.$name();\n'
        '  if (r && typeof r.then === "function") { throw new Error("$_asyncMarker"); }\n'
        '  return r === undefined ? null : r;\n'
        '})()';
    try {
      return _runtime.evaluateJson(code, sourceUrl: '<call:$name>');
    } catch (e) {
      throw _map(e);
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _runtime.dispose();
  }

  void _evalChecked(String code, String sourceName) {
    final JsEvalResult result;
    try {
      result = _runtime.evaluate(code, sourceUrl: sourceName);
    } catch (e) {
      throw _map(e);
    }
    if (result.isError) {
      throw _map(result.stringResult);
    }
  }

  void _checkIdentifier(String name) {
    if (!_identifier.hasMatch(name)) {
      throw PluginException(
        PluginErrorCode.functionMissing,
        'Invalid function name "$name".',
      );
    }
  }

  /// Maps an engine error to a [PluginException]. The first line only: the
  /// engine appends Dart stack traces that are noise for the user.
  PluginException _map(Object error) {
    final text = error.toString();
    final firstLine = text.split('\n').first.trim();
    if (text.contains(_asyncMarker)) {
      return const PluginException(
        PluginErrorCode.asyncNotSupported,
        'getCatalog() returned a Promise. API v1 requires a synchronous '
        'function.',
      );
    }
    if (text.contains('interrupted')) {
      return const PluginException(
        PluginErrorCode.timeout,
        'Plugin exceeded its execution time limit.',
      );
    }
    return PluginException(PluginErrorCode.scriptError, firstLine);
  }
}
