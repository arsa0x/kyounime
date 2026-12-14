import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'content_progress.dart';

/// Stores the latest progress for each episode or chapter in app-private data.
final class ContentProgressRepository {
  ContentProgressRepository({
    Future<Directory> Function()? directoryProvider,
    File? file,
  }) : _directoryProvider =
           directoryProvider ?? getApplicationSupportDirectory,
       _providedFile = file;

  static final instance = ContentProgressRepository();

  final Future<Directory> Function() _directoryProvider;
  final File? _providedFile;
  File? _resolvedFile;
  Map<String, ContentProgress>? _records;
  Future<void>? _loading;
  Future<void> _writeQueue = Future<void>.value();

  Future<File> get _file async {
    final existing = _providedFile ?? _resolvedFile;
    if (existing != null) return existing;

    final directory = await _directoryProvider();
    final progressDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}progress',
    );
    await progressDirectory.create(recursive: true);
    final file = File(
      '${progressDirectory.path}${Platform.pathSeparator}content_progress.json',
    );
    _resolvedFile = file;
    return file;
  }

  Future<void> _load() {
    if (_records != null) return Future<void>.value();
    return _loading ??= _readRecords().whenComplete(() {
      _loading = null;
    });
  }

  Future<void> _readRecords() async {
    final file = await _file;
    if (!await file.exists()) {
      _records = {};
      return;
    }

    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! List) {
      throw const FormatException('Invalid content progress data.');
    }

    final records = <String, ContentProgress>{};
    for (final item in decoded) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid content progress record.');
      }
      final record = ContentProgress.fromJson(item);
      records[record.key] = record;
    }
    _records = records;
  }

  Future<ContentProgress?> getEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) async {
    await _load();
    final key = [
      extensionId,
      contentId,
      entryId,
      kind.name,
    ].map(Uri.encodeComponent).join('/');
    return _records![key];
  }

  Future<ContentProgress?> getLatestForContent({
    required String extensionId,
    required String contentId,
    required ProgressKind kind,
  }) async {
    await _load();
    final matches = _records!.values.where(
      (record) =>
          record.extensionId == extensionId &&
          record.contentId == contentId &&
          record.kind == kind,
    );
    if (matches.isEmpty) return null;
    return matches.reduce(
      (current, next) =>
          current.updatedAt.isAfter(next.updatedAt) ? current : next,
    );
  }

  Future<void> save(ContentProgress progress) async {
    await _load();
    _records![progress.key] = progress;

    final nextWrite = _writeQueue
        .catchError((_) {})
        .then((_) => _persist());
    _writeQueue = nextWrite;
    return nextWrite;
  }

  Future<void> _persist() async {
    final file = await _file;
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    final payload = jsonEncode(
      _records!.values.map((record) => record.toJson()).toList(),
    );
    await temporary.writeAsString(payload, flush: true);
    await temporary.rename(file.path);
  }

  Future<void> flush() => _writeQueue;

  Future<void> deleteEntry({
    required String extensionId,
    required String contentId,
    required String entryId,
    required ProgressKind kind,
  }) async {
    await _load();
    final key = [
      extensionId,
      contentId,
      entryId,
      kind.name,
    ].map(Uri.encodeComponent).join('/');
    if (_records!.remove(key) == null) return;

    final nextWrite = _writeQueue
        .catchError((_) {})
        .then((_) => _persist());
    _writeQueue = nextWrite;
    return nextWrite;
  }
}
