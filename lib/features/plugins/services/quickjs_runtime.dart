import 'dart:isolate';
import 'package:flutter_qjs_next/flutter_qjs.dart';
import 'javascript_runtime.dart';
import 'plugin_host.dart';

class QuickJSRuntime implements JavaScriptRuntime {
  QuickJSRuntime({PluginHost? host}) : _host = host ?? PluginHost();
  final PluginHost _host;

  @override
  Future<List<dynamic>> getCatalog({required String source, required String pluginName}) {
    // A fresh engine runs off the UI isolate; native QuickJS limits interrupt
    // synchronous loops and cap JS heap/stack usage.
    final hostScript = _host.bootstrapScript;
    return Isolate.run(() => _evaluateCatalog(source, hostScript, pluginName));
  }
}

List<dynamic> _evaluateCatalog(String source, String hostScript, String pluginName) {
  final runtime = getJavascriptRuntime(
    xhr: false,
    timeout: 2000,
    memoryLimit: 32 * 1024 * 1024,
    stackSize: 512 * 1024,
  );
  try {
    final host = runtime.evaluate(hostScript, sourceUrl: 'plugin-host.js');
    if (host.isError) throw FormatException('Could not initialize plugin host: ${host.stringResult}');
    final script = runtime.evaluate(source, sourceUrl: '$pluginName/index.js');
    if (script.isError) throw FormatException('Plugin script failed: ${script.stringResult}');
    final dynamic value = runtime.evaluateJson('''
      (() => {
        if (typeof globalThis.getCatalog !== 'function') {
          throw new TypeError('Plugin must define globalThis.getCatalog()');
        }
        return globalThis.getCatalog();
      })()
    ''', sourceUrl: '$pluginName/getCatalog.js');
    if (value is! List) throw const FormatException('getCatalog() must return an array.');
    return List<dynamic>.from(value);
  } catch (error) {
    throw FormatException('Plugin "$pluginName" execution failed: $error');
  } finally {
    runtime.dispose();
  }
}
