import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

abstract interface class ExtensionManagerGateway {
  Future<List<rust.ExtensionInfo>> listExtensions();

  Future<List<rust.BrokenExtensionInfo>> brokenExtensions();

  Future<rust.InstallResult> installExtension(List<int> package);

  Future<rust.InstallResult> installExtensionFromFile(String path);

  bool isExtensionEnabled(String id);

  Future<void> setExtensionEnabled(String id, bool enabled);

  Future<void> uninstallExtension(String id);

  Future<void> rescanExtensions();
}

/// Production adapter between the feature controller and the Rust service.
final class ExtensionServiceManagerGateway implements ExtensionManagerGateway {
  const ExtensionServiceManagerGateway(this.service);

  final ExtensionService service;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    return service.listExtensions();
  }

  @override
  Future<List<rust.BrokenExtensionInfo>> brokenExtensions() async {
    return service.brokenExtensions();
  }

  @override
  Future<rust.InstallResult> installExtension(List<int> package) {
    return service.installExtension(package);
  }

  @override
  Future<rust.InstallResult> installExtensionFromFile(String path) {
    return service.installExtensionFromFile(path);
  }

  @override
  bool isExtensionEnabled(String id) => service.isExtensionEnabled(id);

  @override
  Future<void> setExtensionEnabled(String id, bool enabled) {
    return service.setExtensionEnabled(id: id, enabled: enabled);
  }

  @override
  Future<void> uninstallExtension(String id) {
    return service.uninstallExtension(id);
  }

  @override
  Future<void> rescanExtensions() {
    return service.rescanExtensions();
  }
}
