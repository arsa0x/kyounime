abstract interface class JavaScriptRuntime {
  Future<List<dynamic>> getCatalog({required String source, required String pluginName});
}
