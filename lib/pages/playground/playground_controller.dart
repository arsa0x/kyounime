import 'package:kyounime/core/extensions/extension_playground_service.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/core/extensions/playground/playground_execution.dart';
import 'package:kyounime/core/extensions/playground/playground_request.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

/// Read-only extension catalog required by the Playground controller.
abstract interface class PlaygroundExtensionCatalog {
  Future<List<rust.ExtensionInfo>> listExtensions();
}

/// Production catalog backed by the application extension service.
final class ExtensionServicePlaygroundCatalog
    implements PlaygroundExtensionCatalog {
  const ExtensionServicePlaygroundCatalog(this.extensionService);

  final ExtensionService extensionService;

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    return extensionService.listExtensions();
  }
}

/// Session state and actions for the developer Playground.
///
/// This controller owns UI-facing state. The execution service remains
/// independent from Signals and can be tested or reused separately.
final class ExtensionPlaygroundController {
  ExtensionPlaygroundController({
    PlaygroundExtensionCatalog? catalog,
    ExtensionPlaygroundService? playgroundService,
  }) : _catalog =
           catalog ??
           ExtensionServicePlaygroundCatalog(ExtensionService.instance),
       _playgroundService =
           playgroundService ?? ExtensionPlaygroundService();

  final PlaygroundExtensionCatalog _catalog;
  final ExtensionPlaygroundService _playgroundService;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<String?> selectedExtensionId = signal(null);
  final Signal<rust.CapabilityKind?> selectedCapability = signal(null);

  final Signal<bool> isLoading = signal(false);
  final Signal<bool> isExecuting = signal(false);
  final Signal<Object?> loadError = signal(null);
  final Signal<List<PlaygroundExecution>> history = signal([]);

  Future<void>? _loadingTask;

  rust.ExtensionInfo? get selectedExtension {
    final id = selectedExtensionId.value;
    if (id == null) return null;

    for (final extension in extensions.value) {
      if (extension.id == id) return extension;
    }
    return null;
  }

  List<rust.CapabilityKind> get availableCapabilities {
    return selectedExtension?.capabilities ?? const [];
  }

  PlaygroundExecution? get latestExecution {
    final executions = history.value;
    return executions.isEmpty ? null : executions.first;
  }

  /// Loads installed extensions and keeps the current selection when possible.
  ///
  /// Errors are exposed through [loadError] so the page can render its own
  /// error state without relying on thrown exceptions.
  Future<void> loadExtensions() {
    final pending = _loadingTask;
    if (pending != null) return pending;

    isLoading.value = true;
    loadError.value = null;

    final task = _loadExtensions();
    _loadingTask = task;
    return task;
  }

  Future<void> _loadExtensions() async {
    try {
      final loaded = List<rust.ExtensionInfo>.unmodifiable(
        await _catalog.listExtensions(),
      );
      extensions.value = loaded;

      final currentId = selectedExtensionId.value;
      rust.ExtensionInfo? nextSelection;

      for (final extension in loaded) {
        if (extension.id == currentId) {
          nextSelection = extension;
          break;
        }
      }

      nextSelection ??= loaded.isEmpty ? null : loaded.first;
      selectedExtensionId.value = nextSelection?.id;
      _ensureSupportedCapability(nextSelection);
    } catch (error) {
      loadError.value = error;
    } finally {
      isLoading.value = false;
      _loadingTask = null;
    }
  }

  /// Selects an installed extension. Unknown IDs clear the selection.
  void selectExtension(String? extensionId) {
    rust.ExtensionInfo? selected;
    for (final extension in extensions.value) {
      if (extension.id == extensionId) {
        selected = extension;
        break;
      }
    }

    selectedExtensionId.value = selected?.id;
    _ensureSupportedCapability(selected);
  }

  /// Selects a capability only when the selected extension supports it.
  void selectCapability(rust.CapabilityKind capability) {
    if (availableCapabilities.contains(capability)) {
      selectedCapability.value = capability;
    }
  }

  /// Executes a request and prepends its result to this page session's history.
  ///
  /// Returns null when another request is already running. The request itself
  /// carries its extension ID, so changing the selection while it runs does
  /// not alter the in-flight operation.
  Future<PlaygroundExecution?> execute(PlaygroundRequest request) async {
    if (isExecuting.value) return null;

    isExecuting.value = true;
    try {
      final execution = await _playgroundService.execute(request);
      history.value = List.unmodifiable([execution, ...history.value]);
      return execution;
    } finally {
      isExecuting.value = false;
    }
  }

  /// Clears session history. It does not cancel an in-flight request.
  void clearHistory() {
    history.value = [];
  }

  void _ensureSupportedCapability(rust.ExtensionInfo? extension) {
    if (extension == null || extension.capabilities.isEmpty) {
      selectedCapability.value = null;
      return;
    }

    if (!extension.capabilities.contains(selectedCapability.value)) {
      selectedCapability.value = extension.capabilities.first;
    }
  }
}
