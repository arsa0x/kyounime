import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

/// Loads and filters the sources available on the Home page.
final class HomeController {
  HomeController({ContentGateway? gateway})
    : _gateway =
          gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final ContentGateway _gateway;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<rust.ContentKind> contentKind = signal(rust.ContentKind.anime);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  List<rust.ExtensionInfo> get visibleExtensions => extensions.value
      .where((extension) => extension.contentKinds.contains(contentKind.value))
      .toList(growable: false);

  Future<void>? _loadTask;

  Future<void> load() {
    final pending = _loadTask;
    if (pending != null) return pending;
    isLoading.value = true;
    error.value = null;
    final task = _load();
    _loadTask = task;
    return task;
  }

  Future<void> _load() async {
    try {
      extensions.value = List.unmodifiable(await _gateway.listExtensions());
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
      _loadTask = null;
    }
  }

  void selectContentKind(rust.ContentKind kind) {
    contentKind.value = kind;
  }
}
