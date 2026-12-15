import 'package:kyounime/features/bookmarks/data/bookmark_repository.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust_types;
import 'package:kyounime/src/rust/persistence/bookmarks.dart' as rust;
import 'package:signals/signals.dart';

/// Owns the loaded bookmark list and its mutations for the library feature.
final class BookmarkController {
  BookmarkController({BookmarkRepository? repository})
    : _repository = repository ?? BookmarkRepository.instance;

  final BookmarkRepository _repository;

  final Signal<List<rust.Bookmark>> bookmarks = signal([]);
  final Signal<bool> isLoading = signal(false);
  final Signal<bool> isMutating = signal(false);
  final Signal<Object?> error = signal(null);

  int _requestVersion = 0;
  bool _disposed = false;

  Future<void> initialize() async {
    if (_disposed) return;
    final version = ++_requestVersion;
    isLoading.value = true;
    error.value = null;

    try {
      final result = await _repository.list();
      if (_isCurrent(version)) bookmarks.value = List.unmodifiable(result);
    } catch (cause) {
      if (_isCurrent(version)) error.value = cause;
    } finally {
      if (_isCurrent(version)) isLoading.value = false;
    }
  }

  Future<void> add({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
    required String title,
    String? poster,
    String? url,
  }) async {
    if (_disposed || isMutating.value) return;
    isMutating.value = true;
    error.value = null;
    try {
      await _repository.add(
        contentKind: contentKind,
        extensionId: extensionId,
        contentId: contentId,
        title: title,
        poster: poster,
        url: url,
      );
      await _reloadAfterMutation();
    } catch (cause) {
      if (!_disposed) error.value = cause;
      rethrow;
    } finally {
      if (!_disposed) isMutating.value = false;
    }
  }

  Future<void> remove(rust.Bookmark bookmark) async {
    if (_disposed || isMutating.value) return;
    isMutating.value = true;
    error.value = null;
    try {
      await _repository.remove(
        contentKind: bookmark.contentKind,
        extensionId: bookmark.extensionId,
        contentId: bookmark.contentId,
      );
      await _reloadAfterMutation();
    } catch (cause) {
      if (!_disposed) error.value = cause;
      rethrow;
    } finally {
      if (!_disposed) isMutating.value = false;
    }
  }

  Future<bool> contains({
    required rust_types.ContentKind contentKind,
    required String extensionId,
    required String contentId,
  }) => _repository.contains(
    contentKind: contentKind,
    extensionId: extensionId,
    contentId: contentId,
  );

  Future<void> _reloadAfterMutation() async {
    final result = await _repository.list();
    if (!_disposed) bookmarks.value = List.unmodifiable(result);
  }

  bool _isCurrent(int version) => !_disposed && version == _requestVersion;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _requestVersion++;
    bookmarks.dispose();
    isLoading.dispose();
    isMutating.dispose();
    error.dispose();
  }
}
