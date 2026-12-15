import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/progress/data/content_progress.dart';
import 'package:kyounime/features/progress/data/content_progress_repository.dart';

final class MemoryProgressStore implements ContentProgressStore {
  final Map<String, ContentProgress> records = {};

  String _key(
    String extensionId,
    String contentId,
    String entryId,
    ProgressKind kind,
  ) => [extensionId, contentId, entryId, kind.name].join('/');

  @override
  Future<void> save(ContentProgress progress) async {
    records[progress.key] = progress;
  }

  @override
  Future<ContentProgress?> getEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) async => records[_key(extensionId, contentId, entryId, kind)];

  @override
  Future<ContentProgress?> getLatestForContent({
    required String extensionId,
    required String contentId,
    required ProgressKind kind,
  }) async {
    final matches = records.values.where(
      (record) =>
          record.extensionId == extensionId &&
          record.contentId == contentId &&
          record.kind == kind,
    );
    if (matches.isEmpty) return null;
    return matches.reduce((a, b) => a.updatedAt.isAfter(b.updatedAt) ? a : b);
  }

  @override
  Future<void> deleteEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) async {
    records.remove(_key(extensionId, contentId, entryId, kind));
  }
}

void main() {
  late Directory directory;
  late File legacyFile;
  late MemoryProgressStore store;
  late ContentProgressRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('kyounime-progress-');
    legacyFile = File('${directory.path}/progress/content_progress.json');
    store = MemoryProgressStore();
    repository = ContentProgressRepository(
      store: store,
      directoryProvider: () async => directory,
    );
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  ContentProgress record({
    String entryId = 'episode-1',
    ProgressKind kind = ProgressKind.watch,
    int positionMs = 12000,
    double scrollOffset = 0,
    bool isCompleted = false,
    DateTime? updatedAt,
  }) {
    return ContentProgress(
      extensionId: 'source-a',
      contentId: 'anime-a',
      entryId: entryId,
      kind: kind,
      contentTitle: 'Example',
      entryTitle: 'Episode 1',
      positionMs: positionMs,
      durationMs: 240000,
      scrollOffset: scrollOffset,
      isCompleted: isCompleted,
      updatedAt: updatedAt ?? DateTime.utc(2026, 12, 14),
    );
  }

  test('delegates save and restore to the persistence store', () async {
    await repository.save(record());
    final restored = await repository.getEntry(
      extensionId: 'source-a',
      contentId: 'anime-a',
      entryId: 'episode-1',
      kind: ProgressKind.watch,
    );

    expect(restored?.positionMs, 12000);
    expect(restored?.durationMs, 240000);
    expect(restored?.isCompleted, isFalse);
  });

  test('keeps entries isolated by source, content, entry and kind', () async {
    await repository.save(record());
    await repository.save(record(entryId: 'episode-2', positionMs: 30000));
    await repository.save(
      record(
        entryId: 'chapter-1',
        kind: ProgressKind.read,
        positionMs: 0,
        scrollOffset: 820.5,
      ),
    );

    final chapter = await repository.getEntry(
      extensionId: 'source-a',
      contentId: 'anime-a',
      entryId: 'chapter-1',
      kind: ProgressKind.read,
    );

    expect(chapter?.scrollOffset, 820.5);
    expect(chapter?.positionMs, 0);
    expect(
      await repository.getEntry(
        extensionId: 'source-a',
        contentId: 'anime-a',
        entryId: 'episode-1',
        kind: ProgressKind.read,
      ),
      isNull,
    );
  });

  test('returns the most recently updated entry for a content', () async {
    await repository.save(record());
    await repository.save(
      record(
        entryId: 'episode-2',
        positionMs: 30000,
        updatedAt: DateTime.utc(2026, 12, 15),
      ),
    );

    final latest = await repository.getLatestForContent(
      extensionId: 'source-a',
      contentId: 'anime-a',
      kind: ProgressKind.watch,
    );

    expect(latest?.entryId, 'episode-2');
  });

  test('deletes a single entry without affecting other progress', () async {
    await repository.save(record());
    await repository.save(record(entryId: 'episode-2'));

    await repository.deleteEntry(
      extensionId: 'source-a',
      contentId: 'anime-a',
      entryId: 'episode-1',
      kind: ProgressKind.watch,
    );

    expect(
      await repository.getEntry(
        extensionId: 'source-a',
        contentId: 'anime-a',
        entryId: 'episode-1',
        kind: ProgressKind.watch,
      ),
      isNull,
    );
    expect(
      await repository.getEntry(
        extensionId: 'source-a',
        contentId: 'anime-a',
        entryId: 'episode-2',
        kind: ProgressKind.watch,
      ),
      isNotNull,
    );
  });

  test(
    'imports legacy JSON and renames it only after successful import',
    () async {
      await legacyFile.parent.create(recursive: true);
      await legacyFile.writeAsString(jsonEncode([record().toJson()]));

      final restored = await repository.getEntry(
        extensionId: 'source-a',
        contentId: 'anime-a',
        entryId: 'episode-1',
        kind: ProgressKind.watch,
      );

      expect(restored?.positionMs, 12000);
      expect(await legacyFile.exists(), isFalse);
      expect(await File('${legacyFile.path}.migrated').exists(), isTrue);
    },
  );

  test('does not overwrite newer database progress with legacy data', () async {
    await legacyFile.parent.create(recursive: true);
    await legacyFile.writeAsString(jsonEncode([record().toJson()]));
    await store.save(
      record(positionMs: 50000, updatedAt: DateTime.utc(2026, 12, 16)),
    );

    final restored = await repository.getEntry(
      extensionId: 'source-a',
      contentId: 'anime-a',
      entryId: 'episode-1',
      kind: ProgressKind.watch,
    );

    expect(restored?.positionMs, 50000);
  });

  test('keeps legacy file when import fails', () async {
    await legacyFile.parent.create(recursive: true);
    await legacyFile.writeAsString('{invalid');

    await expectLater(
      repository.getEntry(
        extensionId: 'source-a',
        contentId: 'anime-a',
        entryId: 'episode-1',
        kind: ProgressKind.watch,
      ),
      throwsFormatException,
    );
    expect(await legacyFile.exists(), isTrue);
  });
}
