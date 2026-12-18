import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

/// Measurable storage used by KyouNime.
class StorageUsage {
  const StorageUsage({
    required this.databaseBytes,
    required this.extensionBytes,
    required this.temporaryBytes,
    required this.imageCacheBytes,
    required this.imageCacheEntries,
  });

  final int databaseBytes;
  final int extensionBytes;
  final int temporaryBytes;

  /// Decoded image memory, not persistent disk storage.
  final int imageCacheBytes;
  final int imageCacheEntries;
}

/// Reads app-owned storage and clears only disposable cache locations.
class StorageService {
  StorageService({
    Future<Directory> Function()? supportDirectoryProvider,
    Future<Directory> Function()? temporaryDirectoryProvider,
    ImageCache? imageCache,
  }) : _supportDirectoryProvider =
           supportDirectoryProvider ?? getApplicationSupportDirectory,
       _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? getTemporaryDirectory,
       _imageCache = imageCache ?? PaintingBinding.instance.imageCache;

  final Future<Directory> Function() _supportDirectoryProvider;
  final Future<Directory> Function() _temporaryDirectoryProvider;
  final ImageCache _imageCache;

  static final StorageService instance = StorageService();

  Future<StorageUsage> getUsage() async {
    final support = await _supportDirectoryProvider();
    final temporary = await _temporaryDirectoryProvider();

    final database = File('${support.path}${Platform.pathSeparator}kyounime.db');
    final extensions = Directory(
      '${support.path}${Platform.pathSeparator}extensions',
    );

    return StorageUsage(
      databaseBytes: await _fileSize(database),
      extensionBytes: await _directorySize(extensions),
      temporaryBytes: await _directorySize(temporary),
      imageCacheBytes: _imageCache.currentSizeBytes,
      imageCacheEntries: _imageCache.currentSize,
    );
  }

  /// Deletes entries inside the platform temporary directory, never the
  /// application-support directory where the database and extensions live.
  Future<void> clearTemporaryCache() async {
    final directory = await _temporaryDirectoryProvider();
    if (!await directory.exists()) return;

    await for (final entity in directory.list(followLinks: false)) {
      await entity.delete(recursive: true);
    }
  }

  /// Evicts decoded and live image references from Flutter's in-memory cache.
  void clearImageCache() {
    _imageCache.clear();
    _imageCache.clearLiveImages();
  }

  Future<int> _fileSize(File file) async {
    if (!await file.exists()) return 0;
    return file.length();
  }

  Future<int> _directorySize(Directory directory) async {
    if (!await directory.exists()) return 0;

    var total = 0;
    await for (final entity in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      if (await FileSystemEntity.type(
            entity.path,
            followLinks: false,
          ) ==
          FileSystemEntityType.file) {
        total += await File(entity.path).length();
      }
    }
    return total;
  }
}
