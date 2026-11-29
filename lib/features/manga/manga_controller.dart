import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

enum MangaListingFilter { all, ongoing }

final class MangaEntry {
  const MangaEntry({required this.extension, required this.content});

  final rust.ExtensionInfo extension;
  final rust.ContentSummary content;
}

/// Coordinates Manga discovery using capabilities exposed by installed sources.
final class MangaController {
  MangaController({ContentGateway? gateway})
    : _gateway =
          gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final ContentGateway _gateway;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<List<MangaEntry>> items = signal([]);
  final Signal<MangaListingFilter> filter = signal(MangaListingFilter.all);
  final Signal<String?> selectedExtensionId = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  List<rust.ExtensionInfo> get mangaExtensions => extensions.value
      .where(
        (extension) => extension.contentKinds.contains(rust.ContentKind.manga),
      )
      .toList(growable: false);

  List<rust.ExtensionInfo> get visibleSources {
    final capability = filter.value == MangaListingFilter.ongoing
        ? rust.CapabilityKind.ongoing
        : rust.CapabilityKind.trending;
    return mangaExtensions
        .where((source) => source.capabilities.contains(capability))
        .toList(growable: false);
  }

  MangaEntry? get featured => items.value.isEmpty ? null : items.value.first;

  Future<void> initialize() async {
    isLoading.value = true;
    error.value = null;
    try {
      extensions.value = List.unmodifiable(await _gateway.listExtensions());
      if (selectedExtensionId.value != null &&
          !mangaExtensions.any(
            (source) => source.id == selectedExtensionId.value,
          )) {
        selectedExtensionId.value = null;
      }
      await loadContent();
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> selectFilter(MangaListingFilter value) async {
    if (filter.value == value) return;
    filter.value = value;
    if (!visibleSources.any(
      (source) => source.id == selectedExtensionId.value,
    )) {
      selectedExtensionId.value = null;
    }
    await loadContent();
  }

  Future<void> selectSource(String? extensionId) async {
    if (selectedExtensionId.value == extensionId) return;
    selectedExtensionId.value = extensionId;
    await loadContent();
  }

  Future<void> refresh() => initialize();

  Future<void> loadContent() async {
    final capability = filter.value == MangaListingFilter.ongoing
        ? rust.CapabilityKind.ongoing
        : rust.CapabilityKind.trending;
    final candidates = mangaExtensions
        .where((source) {
          if (selectedExtensionId.value != null &&
              source.id != selectedExtensionId.value) {
            return false;
          }
          return source.capabilities.contains(capability);
        })
        .toList(growable: false);

    isLoading.value = true;
    error.value = null;
    try {
      final results = await Future.wait(
        candidates.map((source) async {
          try {
            final page = filter.value == MangaListingFilter.ongoing
                ? await _gateway.fetchOngoing(extensionId: source.id, page: 1)
                : await _gateway.fetchTrending(extensionId: source.id, page: 1);
            return page.items
                .map(
                  (content) => MangaEntry(extension: source, content: content),
                )
                .toList(growable: false);
          } catch (_) {
            return const <MangaEntry>[];
          }
        }),
      );
      items.value = List.unmodifiable(results.expand((result) => result));
      if (items.value.isEmpty && candidates.isNotEmpty) {
        error.value = StateError(
          'No manga could be loaded from these sources.',
        );
      }
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }
}
