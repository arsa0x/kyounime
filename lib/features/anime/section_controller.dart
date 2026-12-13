import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

enum AnimeSectionType { trending, ongoing, complete, upcoming }

extension AnimeSectionTypeX on AnimeSectionType {
  rust.CapabilityKind get capability => switch (this) {
    AnimeSectionType.trending => rust.CapabilityKind.trending,
    AnimeSectionType.ongoing => rust.CapabilityKind.ongoing,
    AnimeSectionType.complete => rust.CapabilityKind.complete,
    AnimeSectionType.upcoming => rust.CapabilityKind.upcoming,
  };
}

final class AnimeSectionEntry {
  const AnimeSectionEntry({required this.extension, required this.content});

  final rust.ExtensionInfo extension;
  final rust.ContentSummary content;
}

final class AnimeSectionController {
  AnimeSectionController(this._gateway, {required this.type});

  final AnimeSectionType type;
  final ContentGateway _gateway;

  final Signal<List<AnimeSectionEntry>> items = signal([]);
  final Signal<List<rust.ExtensionInfo>> sources = signal([]);
  final Signal<String?> selectedSourceId = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestId = 0;

  Future<void> initialize(List<rust.ExtensionInfo> extensions) async {
    sources.value = List.unmodifiable(
      extensions.where(
        (source) =>
            source.contentKinds.contains(rust.ContentKind.anime) &&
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
              AnimeSectionType.trending => await _gateway.fetchTrending(
                extensionId: source.id,
                page: 1,
              ),
              AnimeSectionType.ongoing => await _gateway.fetchOngoing(
                extensionId: source.id,
                page: 1,
              ),
              AnimeSectionType.complete => await _gateway.fetchComplete(
                extensionId: source.id,
                page: 1,
              ),
              AnimeSectionType.upcoming => await _gateway.fetchUpcoming(
                extensionId: source.id,
                page: 1,
              ),
            };

            return page.items.map(
              (content) =>
                  AnimeSectionEntry(extension: source, content: content),
            );
          } catch (_) {
            return const <AnimeSectionEntry>[];
          }
        }),
      );

      // Ignore responses from older requests.
      if (requestId != _requestId) return;

      items.value = List.unmodifiable(results.expand((result) => result));

      if (items.value.isEmpty && candidates.isNotEmpty) {
        error.value = StateError(
          'No anime could be loaded from these sources.',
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
