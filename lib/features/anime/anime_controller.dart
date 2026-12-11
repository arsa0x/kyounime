import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/features/anime/section_controller.dart';
import 'package:kyounime/features/extensions/shared/content_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals.dart';

final class AnimeController {
  AnimeController({ContentGateway? gateway})
    : _gateway =
          gateway ?? ExtensionServiceContentGateway(ExtensionService.instance) {
    trending = _createSection(AnimeSectionType.trending);
    ongoing = _createSection(AnimeSectionType.ongoing);
    complete = _createSection(AnimeSectionType.complete);
    upcoming = _createSection(AnimeSectionType.upcoming);
  }

  final ContentGateway _gateway;

  late final AnimeSectionController trending;
  late final AnimeSectionController ongoing;
  late final AnimeSectionController complete;
  late final AnimeSectionController upcoming;

  final Signal<List<rust.ExtensionInfo>> extensions = signal([]);
  final Signal<bool> isLoading = signal(false);
  final Signal<Object?> error = signal(null);

  AnimeSectionController _createSection(AnimeSectionType type) {
    return AnimeSectionController(_gateway, type: type);
  }

  Future<void> initialize() async {
    isLoading.value = true;
    error.value = null;

    try {
      extensions.value = List.unmodifiable(await _gateway.listExtensions());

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
    await Future.wait([
      trending.refresh(),
      ongoing.refresh(),
      complete.refresh(),
      upcoming.refresh(),
    ]);
  }

  void dispose() {
    trending.dispose();
    ongoing.dispose();
    complete.dispose();
    upcoming.dispose();

    extensions.dispose();
    isLoading.dispose();
    error.dispose();
  }
}
