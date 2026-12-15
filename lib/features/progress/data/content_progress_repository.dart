import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust_types;
import 'package:kyounime/src/rust/persistence/progress.dart' as rust_progress;

import 'content_progress.dart';

/// Persistence boundary for per-episode and per-chapter progress.
abstract interface class ContentProgressStore {
  Future<void> save(ContentProgress progress);

  Future<ContentProgress?> getEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  });

  Future<ContentProgress?> getLatestForContent({
    required String extensionId,
    required String contentId,
    required ProgressKind kind,
  });

  Future<void> deleteEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  });
}

/// Uses the Rust-owned Stoolap database through ExtensionService.
final class ExtensionServiceContentProgressStore
    implements ContentProgressStore {
  const ExtensionServiceContentProgressStore(this._service);

  final ExtensionService _service;

  rust_types.ProgressKind _toRustKind(ProgressKind kind) => switch (kind) {
    ProgressKind.watch => rust_types.ProgressKind.watch,
    ProgressKind.read => rust_types.ProgressKind.read,
  };

  ContentProgress _fromRust(rust_progress.ContentProgress value) =>
      ContentProgress(
        extensionId: value.extensionId,
        contentId: value.contentId,
        entryId: value.entryId,
        kind: value.kind == rust_types.ProgressKind.watch
            ? ProgressKind.watch
            : ProgressKind.read,
        contentTitle: value.contentTitle,
        entryTitle: value.entryTitle,
        positionMs: value.positionMs,
        durationMs: value.durationMs,
        scrollOffset: value.scrollOffset,
        isCompleted: value.isCompleted,
        updatedAt: DateTime.parse(value.updatedAt),
      );

  rust_progress.ContentProgress _toRust(ContentProgress value) =>
      rust_progress.ContentProgress(
        kind: _toRustKind(value.kind),
        extensionId: value.extensionId,
        contentId: value.contentId,
        entryId: value.entryId,
        contentTitle: value.contentTitle,
        entryTitle: value.entryTitle,
        positionMs: value.positionMs,
        durationMs: value.durationMs,
        scrollOffset: value.scrollOffset,
        isCompleted: value.isCompleted,
        updatedAt: value.updatedAt.toUtc().toIso8601String(),
      );

  @override
  Future<void> save(ContentProgress progress) =>
      _service.saveProgress(_toRust(progress));

  @override
  Future<ContentProgress?> getEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) async {
    final value = await _service.getProgress(
      kind: _toRustKind(kind),
      extensionId: extensionId,
      contentId: contentId,
      entryId: entryId,
    );
    return value == null ? null : _fromRust(value);
  }

  @override
  Future<ContentProgress?> getLatestForContent({
    required String extensionId,
    required String contentId,
    required ProgressKind kind,
  }) async {
    final value = await _service.getLatestProgress(
      kind: _toRustKind(kind),
      extensionId: extensionId,
      contentId: contentId,
    );
    return value == null ? null : _fromRust(value);
  }

  @override
  Future<void> deleteEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) => _service.deleteProgress(
    kind: _toRustKind(kind),
    extensionId: extensionId,
    contentId: contentId,
    entryId: entryId,
  );
}

/// Serializes writes to the Rust-owned progress database.
final class ContentProgressRepository implements ContentProgressStore {
  ContentProgressRepository({ContentProgressStore? store})
    : _store =
          store ??
          ExtensionServiceContentProgressStore(ExtensionService.instance);

  static final instance = ContentProgressRepository();

  final ContentProgressStore _store;
  Future<void> _writeQueue = Future<void>.value();

  @override
  Future<void> save(ContentProgress progress) {
    final nextWrite = _writeQueue
        .catchError((_) {})
        .then((_) => _store.save(progress));
    _writeQueue = nextWrite;
    return nextWrite;
  }

  @override
  Future<ContentProgress?> getEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) => _store.getEntry(
    extensionId: extensionId,
    contentId: contentId,
    entryId: entryId,
    kind: kind,
  );

  @override
  Future<ContentProgress?> getLatestForContent({
    required String extensionId,
    required String contentId,
    required ProgressKind kind,
  }) => _store.getLatestForContent(
    extensionId: extensionId,
    contentId: contentId,
    kind: kind,
  );

  @override
  Future<void> deleteEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) {
    final nextWrite = _writeQueue
        .catchError((_) {})
        .then(
          (_) => _store.deleteEntry(
            extensionId: extensionId,
            contentId: contentId,
            entryId: entryId,
            kind: kind,
          ),
        );
    _writeQueue = nextWrite;
    return nextWrite;
  }

  Future<void> flush() async {
    await _writeQueue;
  }
}
