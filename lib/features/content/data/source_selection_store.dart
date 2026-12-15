import 'package:kyounime/core/extensions/extension_service.dart';

/// Persistence boundary for a section's selected content source.
abstract interface class SourceSelectionStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

/// Stores source selection through the application-level Rust persistence API.
final class ExtensionServiceSourceSelectionStore
    implements SourceSelectionStore {
  const ExtensionServiceSourceSelectionStore(this._service);

  final ExtensionService _service;

  @override
  Future<String?> read(String key) => _service.getPreference(key);

  @override
  Future<void> write(String key, String value) =>
      _service.setPreference(key, value);
}
