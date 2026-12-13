import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

enum MangaSectionType { trending, ongoing, complete, upcoming }

extension MangaSectionTypeX on MangaSectionType {
  rust.CapabilityKind get capability => switch (this) {
    MangaSectionType.trending => rust.CapabilityKind.trending,
    MangaSectionType.ongoing => rust.CapabilityKind.ongoing,
    MangaSectionType.complete => rust.CapabilityKind.complete,
    MangaSectionType.upcoming => rust.CapabilityKind.upcoming,
  };
}

final class MangaSectionEntry {
  const MangaSectionEntry({required this.extension, required this.content});

  final rust.ExtensionInfo extension;
  final rust.ContentSummary content;
}

final class MangaSectionController {
  MangaSectionController(this._gateway, {required this.type});

  final MangaSectionType type;
  final ContentGateway _gateway;

  final Signal<List<MangaSectionEntry>> items = signal([]);
  final Signal<List<rust.ExtensionInfo>> sources = signal([]);
  final Signal<String?> selectedSourceId = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestId = 0;

  Future<void> initialize(List<rust.ExtensionInfo> extensions) async {
    sources.value = List.unmodifiable(
      extensions.where(
        (source) =>
            source.contentKinds.contains(rust.ContentKind.manga) &&
            source.capabilities.contains(type.capability),
      ),
    );

    if (selectedSourceId.value != null &&
        !sources.value.any((source) => source.id == selectedSourceId.value)) {
      selectedSourceId.value = null;
    }

    selectedSourceId.value ??= sources.value.firstOrNull?.id;

    await loadContent();
  }

  Future<void> selectSource(String? sourceId) async {
    if (selectedSourceId.value == sourceId) return;

    selectedSourceId.value = sourceId;
    await loadContent();
  }

  Future<void> refresh() => loadContent();

  Future<void> loadContent() async {
    final requestId = ++_requestId;
    final selectedId = selectedSourceId.value;

    final candidates = sources.value
        .where((source) {
          return selectedId == null || source.id == selectedId;
        })
        .toList(growable: false);

    isLoading.value = true;
    error.value = null;

    try {
      final results = await Future.wait(
        candidates.map((source) async {
          try {
            final page = switch (type) {
              MangaSectionType.trending => await _gateway.fetchTrending(
                extensionId: source.id,
                page: 1,
              ),
              MangaSectionType.ongoing => await _gateway.fetchOngoing(
                extensionId: source.id,
                page: 1,
              ),
              MangaSectionType.complete => await _gateway.fetchComplete(
                extensionId: source.id,
                page: 1,
              ),
              MangaSectionType.upcoming => await _gateway.fetchUpcoming(
                extensionId: source.id,
                page: 1,
              ),
            };

            return page.items.map(
              (content) =>
                  MangaSectionEntry(extension: source, content: content),
            );
          } catch (_) {
            return const <MangaSectionEntry>[];
          }
        }),
      );

      // Ignore responses from older requests.
      if (requestId != _requestId) return;

      items.value = List.unmodifiable(results.expand((result) => result));

      if (items.value.isEmpty && candidates.isNotEmpty) {
        error.value = StateError(
          'No Manga could be loaded from these sources.',
        );
      }
    } catch (cause) {
      if (requestId == _requestId) {
        error.value = cause;
      }
    } finally {
      if (requestId == _requestId) {
        isLoading.value = false;
      }
    }
  }

  void dispose() {
    _requestId++;
    items.dispose();
    sources.dispose();
    selectedSourceId.dispose();
    isLoading.dispose();
    error.dispose();
  }
}
