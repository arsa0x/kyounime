import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

enum AnimeListingFilter { all, ongoing }

final class AnimeEntry {
  const AnimeEntry({required this.extension, required this.content});

  final rust.ExtensionInfo extension;
  final rust.ContentSummary content;
}

/// Coordinates the Anime page using the capabilities exposed by installed
/// extensions. It intentionally does not infer statuses that the API lacks.
final class AnimeController {
  AnimeController({ContentGateway? gateway})
    : _gateway =
          gateway ?? ExtensionServiceContentGateway(ExtensionService.instance);

  final ContentGateway _gateway;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<List<AnimeEntry>> items = signal([]);
  final Signal<AnimeListingFilter> filter = signal(AnimeListingFilter.all);
  final Signal<String?> selectedExtensionId = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);
  final Signal<String> searchQuery = signal('');

  List<rust.ExtensionInfo> get animeExtensions => extensions.value
      .where(
        (extension) => extension.contentKinds.contains(rust.ContentKind.anime),
      )
      .toList(growable: false);

  List<rust.ExtensionInfo> get visibleSources => animeExtensions
      .where((item) {
        final capability = searchQuery.value.isNotEmpty
            ? rust.CapabilityKind.search
            : filter.value == AnimeListingFilter.ongoing
            ? rust.CapabilityKind.ongoing
            : rust.CapabilityKind.trending;
        return item.capabilities.contains(capability);
      })
      .toList(growable: false);

  AnimeEntry? get featured => items.value.isEmpty ? null : items.value.first;

  Future<void> initialize({bool loadInitialContent = true}) async {
    isLoading.value = true;
    error.value = null;
    try {
      extensions.value = List.unmodifiable(await _gateway.listExtensions());
      final available = animeExtensions;
      if (selectedExtensionId.value != null &&
          !available.any((item) => item.id == selectedExtensionId.value)) {
        selectedExtensionId.value = null;
      }
      if (loadInitialContent) await loadContent();
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> selectFilter(AnimeListingFilter value) async {
    if (filter.value == value) return;
    filter.value = value;
    searchQuery.value = '';
    if (!visibleSources.any((item) => item.id == selectedExtensionId.value)) {
      selectedExtensionId.value = null;
    }
    await loadContent();
  }

  Future<void> selectSource(String? extensionId) async {
    if (selectedExtensionId.value == extensionId) return;
    selectedExtensionId.value = extensionId;
    await loadContent();
  }

  Future<void> search(String value) async {
    searchQuery.value = value.trim();
    await loadContent();
  }

  Future<void> refresh() => initialize();

  Future<void> loadContent() async {
    final query = searchQuery.value;
    final candidates = animeExtensions
        .where((extension) {
          if (selectedExtensionId.value != null &&
              extension.id != selectedExtensionId.value) {
            return false;
          }
          final capability = query.isNotEmpty
              ? rust.CapabilityKind.search
              : filter.value == AnimeListingFilter.ongoing
              ? rust.CapabilityKind.ongoing
              : rust.CapabilityKind.trending;
          return extension.capabilities.contains(capability);
        })
        .toList(growable: false);

    isLoading.value = true;
    error.value = null;
    try {
      final results = await Future.wait(
        candidates.map((extension) async {
          try {
            final page = query.isNotEmpty
                ? await _gateway.search(
                    extensionId: extension.id,
                    query: query,
                    page: 1,
                  )
                : filter.value == AnimeListingFilter.ongoing
                ? await _gateway.fetchOngoing(
                    extensionId: extension.id,
                    page: 1,
                  )
                : await _gateway.fetchTrending(
                    extensionId: extension.id,
                    page: 1,
                  );
            return page.items
                .map(
                  (content) =>
                      AnimeEntry(extension: extension, content: content),
                )
                .toList(growable: false);
          } catch (_) {
            return const <AnimeEntry>[];
          }
        }),
      );
      items.value = List.unmodifiable(results.expand((result) => result));
      if (items.value.isEmpty && candidates.isNotEmpty) {
        error.value = StateError(
          'No anime could be loaded from these sources.',
        );
      }
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }
}
