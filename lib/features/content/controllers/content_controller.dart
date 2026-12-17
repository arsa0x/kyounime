import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/features/content/data/content_gateway.dart';
import 'package:kyounime/features/content/data/source_selection_store.dart';
import 'package:kyounime/features/content/controllers/content_search_controller.dart';
import 'package:kyounime/features/content/controllers/section_controller.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

final class ContentController {
  ContentController({
    required this.contentKind,
    ContentGateway? gateway,
    SourceSelectionStore? selectionStore,
  }) : _gateway =
           gateway ?? ExtensionServiceContentGateway(ExtensionService.instance),
       _selectionStore =
           selectionStore ??
           ExtensionServiceSourceSelectionStore(ExtensionService.instance) {
    search = ContentSearchController(_gateway, contentKind: contentKind);
    trending = _createSection(SectionType.trending);
    ongoing = _createSection(SectionType.ongoing);
    complete = _createSection(SectionType.complete);
    upcoming = _createSection(SectionType.upcoming);
  }

  final rust.ContentKind contentKind;
  final ContentGateway _gateway;
  final SourceSelectionStore _selectionStore;

  late final ContentSearchController search;
  late final SectionController trending;
  late final SectionController ongoing;
  late final SectionController complete;
  late final SectionController upcoming;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  SectionController _createSection(SectionType type) {
    return SectionController(
      _gateway,
      type: type,
      contentKind: contentKind,
      selectionStore: _selectionStore,
    );
  }

  Future<void> initialize() async {
    isLoading.value = true;
    error.value = null;

    try {
      extensions.value = List.unmodifiable(await _gateway.listExtensions());
      await search.initialize(extensions.value);

      await Future.wait([
        trending.initialize(extensions.value),
        ongoing.initialize(extensions.value),
        complete.initialize(extensions.value),
        upcoming.initialize(extensions.value),
      ]);
    } catch (cause) {
      error.value = cause;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refresh() async {
    if (search.isSearchActive.value) {
      await search.submit();
      return;
    }

    await Future.wait([
      trending.refresh(),
      ongoing.refresh(),
      complete.refresh(),
      upcoming.refresh(),
    ]);
  }

  void dispose() {
    search.dispose();
    trending.dispose();
    ongoing.dispose();
    complete.dispose();
    upcoming.dispose();

    extensions.dispose();
    isLoading.dispose();
    error.dispose();
  }
}
