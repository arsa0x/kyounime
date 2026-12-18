import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

import 'extension_manager_gateway.dart';
import 'extension_package_picker.dart';

/// UI state and actions for managing installed extensions.
final class ExtensionManagerController {
  ExtensionManagerController({
    ExtensionManagerGateway? gateway,
    ExtensionPackagePicker? packagePicker,
  }) : _gateway =
           gateway ?? ExtensionServiceManagerGateway(ExtensionService.instance),
       _packagePicker =
           packagePicker ?? const FilePickerExtensionPackagePicker();

  final ExtensionManagerGateway _gateway;
  final ExtensionPackagePicker _packagePicker;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<List<rust.BrokenExtensionInfo>> brokenExtensions = signal([]);
  final Signal<Map<String, bool>> enabledStates = signal({});
  final Signal<bool> isLoading = signal(false);
  final Signal<bool> isInstalling = signal(false);
  final Signal<String?> uninstallingExtensionId = signal(null);
  final Signal<Object?> error = signal(null);
  final Signal<String?> notice = signal(null);

  Future<void>? _refreshTask;

  Future<void> refresh() {
    final pending = _refreshTask;
    if (pending != null) return pending;

    isLoading.value = true;
    error.value = null;

    final task = _refresh();
    _refreshTask = task;
    return task;
  }

  Future<void> _refresh() async {
    try {
      final installed = await _gateway.listExtensions();
      final broken = await _gateway.brokenExtensions();

      extensions.value = List.unmodifiable(installed);
      enabledStates.value = Map.unmodifiable({
        for (final extension in installed)
          extension.id: _gateway.isExtensionEnabled(extension.id),
      });
      brokenExtensions.value = List.unmodifiable(broken);
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
      _refreshTask = null;
    }
  }

  /// Opens the platform picker and installs the selected ZIP package.
  ///
  /// Returns the install result, or null when the user cancels or an error
  /// occurs. Errors are exposed through [error].
  Future<rust.InstallResult?> installFromFile() async {
    if (isInstalling.value) return null;

    isInstalling.value = true;
    error.value = null;
    notice.value = null;

    try {
      final package = await _packagePicker.pickPackage();
      if (package == null) return null;

      final path = package.path;
      final bytes = package.bytes;

      final result = path != null
          ? await _gateway.installExtensionFromFile(path)
          : bytes != null
          ? await _gateway.installExtension(bytes)
          : throw StateError('The selected package has no readable data.');

      final previousVersion = result.previousVersion;
      notice.value = previousVersion == null
          ? 'Installed ${result.extension_.name} ${result.extension_.version}.'
          : 'Updated ${result.extension_.name} from $previousVersion '
                'to ${result.extension_.version}.';

      await _refreshAfterMutation();
      return result;
    } catch (cause) {
      error.value = cause;
      return null;
    } finally {
      isInstalling.value = false;
    }
  }

  bool isEnabled(String extensionId) =>
      enabledStates.value[extensionId] ?? true;

  Future<void> setEnabled(String extensionId, bool enabled) async {
    error.value = null;
    notice.value = null;
    try {
      await _gateway.setExtensionEnabled(extensionId, enabled);
      enabledStates.value = Map.unmodifiable({
        ...enabledStates.value,
        extensionId: enabled,
      });
      notice.value = enabled
          ? 'Extension $extensionId enabled.'
          : 'Extension $extensionId disabled.';
    } catch (cause) {
      error.value = cause;
    }
  }

  Future<void> uninstall(String extensionId) async {
    if (uninstallingExtensionId.value != null) return;

    uninstallingExtensionId.value = extensionId;
    error.value = null;
    notice.value = null;

    try {
      await _gateway.uninstallExtension(extensionId);
      notice.value = 'Extension $extensionId was uninstalled.';
      await _refreshAfterMutation();
    } catch (cause) {
      error.value = cause;
    } finally {
      uninstallingExtensionId.value = null;
    }
  }

  /// Ensures a refresh started before a mutation cannot leave stale data.
  Future<void> _refreshAfterMutation() async {
    final pending = _refreshTask;
    if (pending != null) await pending;
    await refresh();
  }

  Future<void> rescan() async {
    error.value = null;
    notice.value = null;

    try {
      await _gateway.rescanExtensions();
      notice.value = 'Extension registry refreshed.';
      await _refreshAfterMutation();
    } catch (cause) {
      error.value = cause;
    }
  }
}
