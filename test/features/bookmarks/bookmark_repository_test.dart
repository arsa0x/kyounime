import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/bookmarks/data/bookmark_repository.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust_types;
import 'package:kyounime/src/rust/persistence/bookmarks.dart' as rust;

void main() {
  late _FakeBookmarkStore store;
  late BookmarkRepository repository;

  setUp(() {
    store = _FakeBookmarkStore();
    repository = BookmarkRepository(store: store);
  });

  test('forwards bookmark metadata to the store', () async {
    await repository.add(
      contentKind: rust_types.ContentKind.anime,
      extensionId: 'source-a',
      contentId: 'frieren',
      title: 'Frieren',
      poster: 'https://example.com/poster.jpg',
      url: 'https://example.com/frieren',
    );

    expect(
      await repository.contains(
        contentKind: rust_types.ContentKind.anime,
        extensionId: 'source-a',
        contentId: 'frieren',
      ),
      isTrue,
    );
    expect((await repository.list()).single.title, 'Frieren');
    expect(
      (await repository.list()).single.poster,
      'https://example.com/poster.jpg',
    );
  });

  test('keeps identical content ids from different sources separate', () async {
    for (final source in ['source-a', 'source-b']) {
      await repository.add(
        contentKind: rust_types.ContentKind.anime,
        extensionId: source,
        contentId: 'same-id',
        title: source,
      );
    }

    expect(await repository.list(), hasLength(2));
  });

  test('keeps anime and manga identities separate', () async {
    await repository.add(
      contentKind: rust_types.ContentKind.anime,
      extensionId: 'source-a',
      contentId: 'same-id',
      title: 'Anime',
    );
    await repository.add(
      contentKind: rust_types.ContentKind.manga,
      extensionId: 'source-a',
      contentId: 'same-id',
      title: 'Manga',
    );

    expect(await repository.list(), hasLength(2));
  });

  test('removes only the matching bookmark', () async {
    for (final source in ['source-a', 'source-b']) {
      await repository.add(
        contentKind: rust_types.ContentKind.anime,
        extensionId: source,
        contentId: 'same-id',
        title: source,
      );
    }

    await repository.remove(
      contentKind: rust_types.ContentKind.anime,
      extensionId: 'source-a',
      contentId: 'same-id',
    );

    expect(await repository.list(), hasLength(1));
    expect((await repository.list()).single.extensionId, 'source-b');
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
