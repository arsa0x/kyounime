import 'plugin_host.dart';

/// Resource limits applied to every plugin execution.
class RuntimeLimits {
  const RuntimeLimits({
    this.timeoutMs = 2000,
    this.memoryLimitBytes = 16 * 1024 * 1024,
    this.stackSizeBytes = 512 * 1024,
  });

  /// Wall-clock budget for JS execution (engine-level interrupt).
  final int timeoutMs;
  final int memoryLimitBytes;
  final int stackSizeBytes;
}

/// Engine abstraction. One instance runs one plugin once and is then disposed.
/// All methods throw [PluginException] for recoverable failures.
abstract class JavaScriptRuntime {
  /// Exposes exactly the functions in [host] to scripts as the global `host`.
  void installHost(PluginHost host);

  /// Evaluates [source] as a CommonJS-style script. The script publishes its
  /// API by assigning to `module.exports`. Throws `scriptError` on syntax or
  /// top-level runtime errors.
  void loadModule(String source, {required String sourceName});

  /// Whether the loaded module exports a function called [name].
  bool hasFunction(String name);

  /// Calls the exported zero-argument function [name] synchronously and returns
  /// its result decoded from JSON (maps, lists, strings, numbers, bools, null).
  /// Promises are rejected with `asyncNotSupported`.
  Object? callFunctionJson(String name);

  /// Releases the native engine. Safe to call more than once.
  void dispose();
}
