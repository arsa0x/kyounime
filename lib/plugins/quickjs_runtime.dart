import 'dart:async';
import 'dart:convert';

import 'package:flutter_qjs_next/flutter_qjs.dart';

import 'javascript_runtime.dart';
import 'models.dart';
import 'plugin_bootstrap.dart';
import 'plugin_host.dart';

/// [JavaScriptRuntime] backed by `flutter_qjs_next` (QuickJS over dart:ffi).
///
/// APIs used (verified against flutter_qjs_next 1.5.2 source):
/// `getJavascriptRuntime(timeout:, memoryLimit:, stackSize:, webApis:)`,
/// `JsWebApis.none()`, `JavascriptRuntime.evaluate` / `evaluateJson` /
/// `setupBridge` / `dispose`, and `JsEvalResult.isError` / `stringResult`.
/// Added for async plugins (from the package's bridge docs, NOT yet verified
/// against the source): `onMessage` (handler may return a Future, which
/// reaches JS as a Promise), `evaluateAsync`, `executePendingJob` and
/// `handlePromise`.
///
/// Engine behaviour: plain ECMAScript only. No console, timers, fetch or
/// module loader are installed (`JsWebApis.none()`), so ES `import`/`export`
/// are unsupported and plugins use `module.exports`. `async`/`await` and
/// Promises are plain language features and work; the only source of
/// asynchrony is the host `http` API.
class QuickJsPluginRuntime implements JavaScriptRuntime {
  QuickJsPluginRuntime(RuntimeLimits limits)
      : _asyncTimeout = Duration(milliseconds: limits.asyncTimeoutMs),
        _runtime = getJavascriptRuntime(
          timeout: limits.timeoutMs,
          memoryLimit: limits.memoryLimitBytes,
          stackSize: limits.stackSizeBytes,
          webApis: const JsWebApis.none(),
        );

  final JavascriptRuntime _runtime;
  final Duration _asyncTimeout;
  bool _disposed = false;

  static final RegExp _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  @override
  void installHost(PluginHost host) {
    final names = host.functions.keys.toList();
    for (final name in names) {
      assert(_identifier.hasMatch(name));
      final handler = host.functions[name]!;
      _runtime.setupBridge('host.$name', (dynamic args) => handler(args));
    }
    // Channels that answer: `http` (a Future, i.e. a Promise in JS) and `html`
    // (a plain value, returned synchronously). Both return JSON text.
    final apis = host.apis;
    for (final entry in apis.entries) {
      final handler = entry.value;
      _runtime.onMessage('api.${entry.key}', (dynamic args) => handler(args));
    }
    // The bootstrap captures sendMessage in a closure, exposes frozen globals,
    // then removes the raw bridge so scripts cannot reach other channels.
    _evalChecked(
      buildHostBootstrap(
        functions: names,
        http: apis.containsKey('http'),
        html: apis.containsKey('html'),
      ),
      '<host-bootstrap>',
    );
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
  Future<Object?> callFunctionJson(String name, {Object? args}) async {
    _checkIdentifier(name);
    // The arguments travel as a JS string literal holding JSON (jsonEncode
    // twice: once to JSON, once to quote it), so no data is ever spliced into
    // the script as code. Fresh objects are created inside the engine.
    final argsLiteral = jsonEncode(jsonEncode(args));
    // Always run through an async wrapper: `await` accepts plain values and
    // Promises alike, and the result is serialized inside the engine.
    final code = '(async function () {\n'
        '  var r = await globalThis.__plugin.$name(JSON.parse($argsLiteral));\n'
        '  return JSON.stringify(r === undefined ? null : r);\n'
        '})()';
    try {
      final pending =
          await _runtime.evaluateAsync(code, sourceUrl: '<call:$name>');
      if (pending.isError) throw _map(pending.stringResult);
      _runtime.executePendingJob();
      final done = await _runtime.handlePromise(pending).timeout(_asyncTimeout);
      if (done.isError) throw _map(done.stringResult);
      return _decodeResult(done.stringResult, name);
    } on PluginException {
      rethrow;
    } on TimeoutException {
      throw const PluginException(
        PluginErrorCode.timeout,
        'Plugin exceeded its execution time limit.',
      );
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

  Object? _decodeResult(String text, String name) {
    try {
      return jsonDecode(text);
    } on FormatException {
      throw PluginException(
        PluginErrorCode.invalidResponse,
        '$name() returned something that is not JSON-serializable.',
      );
    }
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
    if (text.contains('interrupted')) {
      return const PluginException(
        PluginErrorCode.timeout,
        'Plugin exceeded its execution time limit.',
      );
    }
    return PluginException(PluginErrorCode.scriptError, firstLine);
  }
}
