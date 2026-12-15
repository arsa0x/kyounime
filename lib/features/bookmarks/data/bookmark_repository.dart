import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust_types;
import 'package:kyounime/src/rust/persistence/bookmarks.dart' as rust;

/// Persistence boundary for the local content library.
abstract interface class BookmarkStore {
  Future<void> add({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
    required String title,
    String? poster,
    String? url,
  });

  Future<List<rust.Bookmark>> list();

  Future<bool> contains({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  });

  Future<void> remove({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  });
}

/// Uses the Rust persistence API through the application service boundary.
final class ExtensionServiceBookmarkStore implements BookmarkStore {
  const ExtensionServiceBookmarkStore(this._service);

  final ExtensionService _service;

  @override
  Future<void> add({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
    required String title,
    String? poster,
    String? url,
  }) => _service.addBookmark(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
    title: title,
    poster: poster,
    url: url,
  );

  @override
  Future<List<rust.Bookmark>> list() => _service.listBookmarks();

  @override
  Future<bool> contains({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) => _service.isBookmarked(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
  );

  @override
  Future<void> remove({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) => _service.removeBookmark(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
  );
}

/// Feature-level repository; keeps callers independent from generated FRB APIs.
final class BookmarkRepository {
  BookmarkRepository({BookmarkStore? store})
    : _store =
          store ?? ExtensionServiceBookmarkStore(ExtensionService.instance);

  static final instance = BookmarkRepository();

  final BookmarkStore _store;

  Future<void> add({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
    required String title,
    String? poster,
    String? url,
  }) => _store.add(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
    title: title,
    poster: poster,
    url: url,
  );

  Future<List<rust.Bookmark>> list() => _store.list();

  Future<bool> contains({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) => _store.contains(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
  );

  Future<void> remove({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) => _store.remove(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
  );
}
