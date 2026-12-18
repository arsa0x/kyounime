import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/data/source_selection_store.dart';
import 'package:kyounime/features/content/models/section_entry.dart';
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

final class SectionController {
  SectionController(
    this._gateway, {
    required this.type,
    required this.contentKind,
    required SourceSelectionStore selectionStore,
  }) : _selectionStore = selectionStore;

  static const _allSourcesValue = '__all_sources__';

  final SectionType type;
  final rust.ContentKind contentKind;
  final ContentGateway _gateway;
  final SourceSelectionStore _selectionStore;

  final Signal<List<SectionEntry>> items = signal([]);
  final Signal<List<rust.ExtensionInfo>> sources = signal([]);
  final Signal<List<ContentFailure>> sourceFailures = signal([]);

  /// A null value represents the explicit "All Sources" selection.
  final Signal<String?> selectedSourceId = signal(null);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestId = 0;
  String? _storedSelection;

  String get _preferenceKey =>
      'content.source_selection.v1.${contentKind.name}.${type.name}';

  Future<void> initialize(List<rust.ExtensionInfo> extensions) async {
    sources.value = List.unmodifiable(
      extensions.where(
        (source) =>
            source.contentKinds.contains(contentKind) &&
            source.capabilities.contains(type.capability),
      ),
    );

    // Read on each initialization so a source that was temporarily missing
    // can become selected again when it is available.
    _storedSelection = await _selectionStore.read(_preferenceKey);
    final preferredId = _storedSelection;

    if (preferredId == null) {
      // Preserve the original first-available-source default.
      selectedSourceId.value = sources.value.firstOrNull?.id;
    } else if (preferredId == _allSourcesValue) {
      selectedSourceId.value = null;
    } else {
      // Keep the stored ID even while unavailable; use a session fallback
      // without overwriting the user's preference.
      selectedSourceId.value =
          sources.value.any((source) => source.id == preferredId)
          ? preferredId
          : sources.value.firstOrNull?.id;
    }

    await loadContent();
  }

  Future<void> selectSource(String? sourceId) async {
    if (sourceId != null &&
        !sources.value.any((source) => source.id == sourceId)) {
      return;
    }

    final preferenceValue = sourceId ?? _allSourcesValue;
    if (selectedSourceId.value == sourceId &&
        _storedSelection == preferenceValue) {
      return;
    }

    // Persist before changing the visible selection. A storage error should
    // not leave the UI claiming a choice that will be lost on restart.
    await _selectionStore.write(_preferenceKey, preferenceValue);
    _storedSelection = preferenceValue;
    selectedSourceId.value = sourceId;
    await loadContent();
  }

  Future<void> refresh() => loadContent();

  Future<void> loadContent() async {
    final requestId = ++_requestId;
    final selectedId = selectedSourceId.value;

    final candidates = sources.value
        .where((source) => selectedId == null || source.id == selectedId)
        .toList(growable: false);

    isLoading.value = true;
    error.value = null;
    sourceFailures.value = [];

    try {
      final failures = <ContentFailure>[];
      final results = await Future.wait([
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
          } catch (cause) {
            failures.add(
              ContentFailure.from(
                cause,
                operation: ContentOperation.loadSection,
                sourceId: source.id,
                sourceName: source.name,
              ),
            );
            return const <SectionEntry>[];
          }
        }),
      );

      if (requestId != _requestId) return;

      items.value = List.unmodifiable(results.expand((result) => result));
      sourceFailures.value = List.unmodifiable(failures);

      if (items.value.isEmpty && failures.isNotEmpty) {
        error.value = failures.first;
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
    sourceFailures.dispose();
    selectedSourceId.dispose();
    isLoading.dispose();
    error.dispose();
  }
}
