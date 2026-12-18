import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/storage/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory support;
  late Directory temporary;
  late ImageCache imageCache;
  late StorageService service;

  setUp(() async {
    support = await Directory.systemTemp.createTemp('kyounime-support-');
    temporary = await Directory.systemTemp.createTemp('kyounime-temp-');
    imageCache = ImageCache();
    service = StorageService(
      supportDirectoryProvider: () async => support,
      temporaryDirectoryProvider: () async => temporary,
      imageCache: imageCache,
    );
  });

  tearDown(() async {
    await support.delete(recursive: true);
    await temporary.delete(recursive: true);
  });

  test('reports database, extension, temporary and image cache usage', () async {
    await File('${support.path}/kyounime.db').writeAsBytes([1, 2, 3, 4]);
    final extension = Directory('${support.path}/extensions/demo');
    await extension.create(recursive: true);
    await File('${extension.path}/main.js').writeAsBytes([1, 2, 3]);
    await File('${temporary.path}/response.tmp').writeAsBytes([1, 2]);

    final usage = await service.getUsage();

    expect(usage.databaseBytes, 4);
    expect(usage.extensionBytes, 3);
    expect(usage.temporaryBytes, 2);
    expect(usage.imageCacheBytes, 0);
    expect(usage.imageCacheEntries, 0);
  });

  test('temporary cleanup preserves database and installed extensions', () async {
    final database = File('${support.path}/kyounime.db');
    await database.writeAsBytes([1, 2, 3]);
    final extension = File('${support.path}/extensions/demo/main.js');
    await extension.parent.create(recursive: true);
    await extension.writeAsString('export default {};');
    final temporaryFile = File('${temporary.path}/response.tmp');
    await temporaryFile.writeAsString('temporary');

    await service.clearTemporaryCache();

    expect(await temporaryFile.exists(), isFalse);
    expect(await database.readAsBytes(), [1, 2, 3]);
    expect(await extension.readAsString(), 'export default {};');
    expect((await service.getUsage()).temporaryBytes, 0);
  });

  test('image cleanup is safe when cache is empty', () {
    service.clearImageCache();

    expect(imageCache.currentSizeBytes, 0);
    expect(imageCache.currentSize, 0);
  });

  test('storage read errors are propagated instead of reporting zero', () async {
    final failing = StorageService(
      supportDirectoryProvider: () async =>
          throw const FileSystemException('support directory unavailable'),
      temporaryDirectoryProvider: () async => temporary,
      imageCache: imageCache,
    );

    await expectLater(failing.getUsage(), throwsA(isA<FileSystemException>()));
  });
}
