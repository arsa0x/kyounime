/// The complete, explicit surface that plugins can call back into.
///
/// API v1 exposes a single function, `host.log(message)`. There is no network,
/// filesystem, timer or native access. Adding a capability means adding it
/// here, on purpose.
class PluginHost {
  PluginHost({void Function(String message)? onLog}) : _onLog = onLog;

  static const int maxLogMessages = 100;
  static const int maxLogLength = 500;

  final void Function(String message)? _onLog;
  int _logCount = 0;

  /// Names of the functions exposed to JS as `host.<name>`. Names must be
  /// plain identifiers.
  Map<String, void Function(Object? argument)> get functions => {
        'log': _log,
      };

  void _log(Object? argument) {
    if (_logCount >= maxLogMessages) return;
    _logCount++;
    var text = argument?.toString() ?? '';
    if (text.length > maxLogLength) text = text.substring(0, maxLogLength);
    _onLog?.call(text);
  }
}
