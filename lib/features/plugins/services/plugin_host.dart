/// The deliberately tiny host API exposed to plugin scripts.
/// No filesystem, network, credentials, or native Dart callbacks are available.
class PluginHost {
  String get bootstrapScript => '''
    Object.defineProperty(globalThis, 'pluginHost', {
      value: Object.freeze({ apiVersion: 1 }),
      writable: false,
      configurable: false,
      enumerable: true
    });
  ''';
}
