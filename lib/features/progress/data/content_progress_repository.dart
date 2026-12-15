import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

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

/// Imports the legacy JSON file once, then uses the Rust database exclusively.
final class ContentProgressRepository implements ContentProgressStore {
  ContentProgressRepository({
    ContentProgressStore? store,
    Future<Directory> Function()? directoryProvider,
    File? legacyFile,
  }) : _store =
           store ??
           ExtensionServiceContentProgressStore(ExtensionService.instance),
       _directoryProvider = directoryProvider ?? getApplicationSupportDirectory,
       _providedLegacyFile = legacyFile;

  static final instance = ContentProgressRepository();

  final ContentProgressStore _store;
  final Future<Directory> Function() _directoryProvider;
  final File? _providedLegacyFile;
  File? _resolvedLegacyFile;
  Future<void>? _importing;
  Future<void> _writeQueue = Future<void>.value();
  bool _legacyImportComplete = false;

  Future<File> get _legacyFile async {
    final existing = _providedLegacyFile ?? _resolvedLegacyFile;
    if (existing != null) return existing;

    final directory = await _directoryProvider();
    final file = File(
      '${directory.path}${Platform.pathSeparator}progress'
      '${Platform.pathSeparator}content_progress.json',
    );
    _resolvedLegacyFile = file;
    return file;
  }

  Future<void> _ensureLegacyImported() {
    if (_legacyImportComplete) return Future<void>.value();
    return _importing ??= _importLegacy().whenComplete(() {
      _importing = null;
    });
  }

  Future<void> _importLegacy() async {
    final file = await _legacyFile;
    if (!await file.exists()) {
      _legacyImportComplete = true;
      return;
    }

    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! List) {
      throw const FormatException('Invalid legacy content progress data.');
    }

    final records = <ContentProgress>[];
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid legacy content progress record.');
      }
      records.add(ContentProgress.fromJson(item));
    }

    // Keep the original file until every record has been imported successfully.
    for (final record in records) {
      final current = await _store.getEntry(
        extensionId: record.extensionId,
        contentId: record.contentId,
        entryId: record.entryId,
        kind: record.kind,
      );
      if (current == null || record.updatedAt.isAfter(current.updatedAt)) {
        await _store.save(record);
      }
    }

    await file.rename('${file.path}.migrated');
    _legacyImportComplete = true;
  }

  @override
  Future<void> save(ContentProgress progress) async {
    await _ensureLegacyImported();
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
  }) async {
    await _ensureLegacyImported();
    return _store.getEntry(
      extensionId: extensionId,
      contentId: contentId,
      entryId: entryId,
      kind: kind,
    );
  }

  @override
  Future<ContentProgress?> getLatestForContent({
    required String extensionId,
    required String contentId,
    required ProgressKind kind,
  }) async {
    await _ensureLegacyImported();
    return _store.getLatestForContent(
      extensionId: extensionId,
      contentId: contentId,
      kind: kind,
    );
  }

  @override
  Future<void> deleteEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) async {
    await _ensureLegacyImported();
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
    await _ensureLegacyImported();
    await _writeQueue;
  }
}
