import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/storage/storage_service.dart';
import 'package:kyounime/features/more/storage_page.dart';
import 'package:kyounime/shared/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows storage categories and keeps persistent data read-only', (
    tester,
  ) async {
    late Directory support;
    late Directory temporary;
    late Directory extension;
    late StorageService service;

    // Real filesystem operations must run outside testWidgets' fake-async
    // zone. Otherwise even createTemp/writeAsString can remain pending.
    await tester.runAsync(() async {
      support = await Directory.systemTemp.createTemp('kyounime-support-');
      temporary = await Directory.systemTemp.createTemp('kyounime-temp-');
      service = StorageService(
        supportDirectoryProvider: () async => support,
        temporaryDirectoryProvider: () async => temporary,
        imageCache: ImageCache(),
      );

      await File('${support.path}/kyounime.db').writeAsBytes([1, 2, 3]);
      extension = Directory('${support.path}/extensions/demo');
      await extension.create(recursive: true);
      await File('${extension.path}/main.js').writeAsString(
        'export default {};',
      );
      await File('${temporary.path}/cache.tmp').writeAsString('cache');
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoragePage(service: service),
      ),
    );

    // Let the real filesystem work started by StoragePage.initState complete.
    await tester.runAsync(() async {
      await service.getUsage();
    });
    await tester.pump();

    expect(find.text('Application data'), findsOneWidget);
    expect(find.text('Database'), findsOneWidget);
    expect(find.text('Installed extensions'), findsOneWidget);
    expect(find.text('Temporary files'), findsOneWidget);
    expect(find.text('Image memory cache'), findsOneWidget);
    expect(
      find.text('Preferences, bookmarks and viewing progress'),
      findsOneWidget,
    );
    expect(find.text('Clear'), findsNWidgets(2));

    await tester.tap(find.widgetWithText(TextButton, 'Clear').first);
    await tester.pumpAndSettle();
    expect(find.text('Clear temporary files?'), findsOneWidget);
    expect(find.textContaining('Bookmarks'), findsOneWidget);

    await tester.tap(find.text('Clear').last);

    // The page starts an asynchronous filesystem deletion from the tap
    // callback. Let real I/O progress before pumping its completion.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    final filesRemain = await tester.runAsync(() async {
      return await File('${temporary.path}/cache.tmp').exists() ||
          !await File('${support.path}/kyounime.db').exists() ||
          !await File('${extension.path}/main.js').exists();
    });

    expect(filesRemain, isFalse);

    await tester.runAsync(() async {
      await support.delete(recursive: true);
      await temporary.delete(recursive: true);
    });
  });
}
