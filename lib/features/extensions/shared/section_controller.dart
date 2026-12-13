import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

enum SectionType { trending, ongoing, complete, upcoming }

extension SectionTypeX on SectionType {
  rust.CapabilityKind get capability => switch (this) {
    SectionType.trending => rust.CapabilityKind.trending,
    SectionType.ongoing => rust.CapabilityKind.ongoing,
    SectionType.complete => rust.CapabilityKind.complete,
    SectionType.upcoming => rust.CapabilityKind.upcoming,
  };
}

final class SectionEntry {
  const SectionEntry({required this.extension, required this.content});

  final rust.ExtensionInfo extension;
  final rust.ContentSummary content;
}

final class SectionController {
  SectionController(
    this._gateway, {
    required this.type,
    required this.contentKind,
  });

  final SectionType type;
  final rust.ContentKind contentKind;
  final ContentGateway _gateway;

  final Signal<List<SectionEntry>> items = signal([]);
  final Signal<List<rust.ExtensionInfo>> sources = signal([]);
  final Signal<String?> selectedSourceId = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestId = 0;

  Future<void> initialize(List<rust.ExtensionInfo> extensions) async {
    sources.value = List.unmodifiable(
      extensions.where(
        (source) =>
            source.contentKinds.contains(contentKind) &&
            source.capabilities.contains(type.capability),
      ),
    );

    if (selectedSourceId.value != null &&
        !sources.value.any((source) => source.id == selectedSourceId.value)) {
      selectedSourceId.value = null;
    }

    selectedSourceId.value ??= sources.value.firstOrNull?.id;

    await loadContent(allSources: true);
  }

  Future<void> selectSource(String? sourceId) async {
    if (selectedSourceId.value == sourceId) return;

    selectedSourceId.value = sourceId;
    await loadContent();
  }

  Future<void> refresh() => loadContent();

  Future<void> loadContent({bool allSources = false}) async {
    final requestId = ++_requestId;
    final selectedId = selectedSourceId.value;

    final candidates = sources.value
        .where(
          (source) =>
              allSources || selectedId == null || source.id == selectedId,
        )
        .toList(growable: false);

    isLoading.value = true;
    error.value = null;

    try {
      final results = await Future.wait(
        candidates.map((source) async {
          try {
            final page = await _gateway.fetchSection(
              extensionId: source.id,
              contentKind: contentKind,
              capability: type.capability,
              page: 1,
            );

            return page.items.map(
              (content) => SectionEntry(extension: source, content: content),
            );
          } catch (_) {
            return const <SectionEntry>[];
          }
        }),
      );

      if (requestId != _requestId) return;

      items.value = List.unmodifiable(results.expand((result) => result));

      if (items.value.isEmpty && candidates.isNotEmpty) {
        error.value = StateError(
          'No content could be loaded from these sources.',
        );
      }
    } catch (cause) {
      if (requestId == _requestId) error.value = cause;
    } finally {
      if (requestId == _requestId) isLoading.value = false;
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
