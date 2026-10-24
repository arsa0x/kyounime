import 'plugin_host.dart';

/// Resource limits applied to every plugin execution.
class RuntimeLimits {
  const RuntimeLimits({
    this.timeoutMs = 2000,
    this.asyncTimeoutMs = 30000,
    this.memoryLimitBytes = 16 * 1024 * 1024,
    this.stackSizeBytes = 512 * 1024,
  });

  /// Budget for JavaScript execution itself (engine-level interrupt). Time the
  /// script spends waiting for host calls such as `http` is not meant to count
  /// against it.
  final int timeoutMs;

  /// Wall-clock budget for the whole run, including awaiting `http` requests.
  final int asyncTimeoutMs;
  final int memoryLimitBytes;
  final int stackSizeBytes;
}

/// Engine abstraction. One instance runs one plugin once and is then disposed.
/// All methods throw [PluginException] for recoverable failures.
abstract class JavaScriptRuntime {
  /// Exposes exactly what [host] offers to scripts: the global `host`, plus
  /// `http` and `HTML` when the host provides them.
  void installHost(PluginHost host);

  /// Evaluates [source] as a CommonJS-style script. The script publishes its
  /// API by assigning to `module.exports`. Throws `scriptError` on syntax or
  /// top-level runtime errors.
  void loadModule(String source, {required String sourceName});

  /// Whether the loaded module exports a function called [name].
  bool hasFunction(String name);

  /// Calls the exported function [name] with ONE argument, [args] (anything
  /// JSON-encodable, or null), and returns its result decoded from JSON
  /// (maps, lists, strings, numbers, bools, null). The function may be `async`
  /// (or return a Promise): the result is awaited, up to
  /// [RuntimeLimits.asyncTimeoutMs], so plugins can `await http.get(...)`.
  Future<Object?> callFunctionJson(String name, {Object? args});

  /// Releases the native engine. Safe to call more than once.
  void dispose();
}
