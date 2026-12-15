import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/bookmarks/controllers/bookmark_controller.dart';
import 'package:kyounime/features/bookmarks/data/bookmark_repository.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust_types;
import 'package:kyounime/src/rust/persistence/bookmarks.dart' as rust;

void main() {
  late _FakeBookmarkStore store;
  late BookmarkController controller;

  setUp(() {
    store = _FakeBookmarkStore();
    controller = BookmarkController(
      repository: BookmarkRepository(store: store),
    );
  });

  tearDown(() => controller.dispose());

  test('loads persisted bookmarks', () async {
    await store.add(
      contentKind: rust_types.ContentKind.anime,
      extensionId: 'alpha',
      contentId: 'frieren',
      title: 'Frieren',
    );

    await controller.initialize();

    expect(controller.bookmarks.value.single.title, 'Frieren');
    expect(controller.isLoading.value, isFalse);
    expect(controller.error.value, isNull);
  });

  test('adds and removes bookmarks while keeping the list in sync', () async {
    await controller.add(
      contentKind: rust_types.ContentKind.manga,
      extensionId: 'komiku',
      contentId: 'witch-hat',
      title: 'Witch Hat Atelier',
    );

    expect(controller.bookmarks.value, hasLength(1));
    expect(
      controller.bookmarks.value.single.contentKind,
      rust_types.ContentKind.manga,
    );

    await controller.remove(controller.bookmarks.value.single);

    expect(controller.bookmarks.value, isEmpty);
    expect(controller.error.value, isNull);
  });
}

final class _FakeBookmarkStore implements BookmarkStore {
  final Map<String, rust.Bookmark> records = {};

  String _key(rust_types.ContentKind kind, String source, String content) =>
      '${kind.name}/$source/$content';

  @override
  Future<void> add({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
    required String title,
    String? poster,
    String? url,
  }) async {
    records.putIfAbsent(
      _key(contentKind, extensionId, contentId),
      () => rust.Bookmark(
        contentKind: contentKind,
        extensionId: extensionId,
        contentId: contentId,
        title: title,
        poster: poster,
        url: url,
      ),
    );
  }

  @override
  Future<List<rust.Bookmark>> list() async => records.values.toList();

  @override
  Future<bool> contains({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) async => records.containsKey(_key(contentKind, extensionId, contentId));

  @override
  Future<void> remove({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) async {
    records.remove(_key(contentKind, extensionId, contentId));
  }
}
