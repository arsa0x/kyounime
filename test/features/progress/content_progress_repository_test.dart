import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/progress/data/content_progress.dart';
import 'package:kyounime/features/progress/data/content_progress_repository.dart';

void main() {
  late Directory directory;
  late ContentProgressRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('kyounime-progress-');
    repository = ContentProgressRepository(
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
      updatedAt: DateTime.utc(2026, 12, 14),
    );
  }

  test('saves and restores progress after repository recreation', () async {
    await repository.save(record());

    final restored = ContentProgressRepository(
      directoryProvider: () async => directory,
    );
    final result = await restored.getEntry(
      extensionId: 'source-a',
      contentId: 'anime-a',
      entryId: 'episode-1',
      kind: ProgressKind.watch,
    );

    expect(result?.positionMs, 12000);
    expect(result?.durationMs, 240000);
    expect(result?.isCompleted, isFalse);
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
      ContentProgress(
        extensionId: 'source-a',
        contentId: 'anime-a',
        entryId: 'episode-2',
        kind: ProgressKind.watch,
        contentTitle: 'Example',
        entryTitle: 'Episode 2',
        positionMs: 30000,
        durationMs: 240000,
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
}
