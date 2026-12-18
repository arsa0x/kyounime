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
    final support = await Directory.systemTemp.createTemp('kyounime-support-');
    final temporary = await Directory.systemTemp.createTemp('kyounime-temp-');
    final service = StorageService(
      supportDirectoryProvider: () async => support,
      temporaryDirectoryProvider: () async => temporary,
      imageCache: ImageCache(),
    );

    await File('${support.path}/kyounime.db').writeAsBytes([1, 2, 3]);
    final extension = Directory('${support.path}/extensions/demo');
    await extension.create(recursive: true);
    await File('${extension.path}/main.js').writeAsString('export default {};');
    await File('${temporary.path}/cache.tmp').writeAsString('cache');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoragePage(service: service),
      ),
    );
    // Storage usage reads the filesystem asynchronously. Wait for that work
    // outside the fake-async test clock before pumping the completed frame;
    // pumpAndSettle would wait forever on the indeterminate loading spinner.
    await tester.runAsync(() async {
      await service.getUsage();
    });
    await tester.pump();

    expect(find.text('Application data'), findsOneWidget);
    expect(find.text('Database'), findsOneWidget);
    expect(find.text('Installed extensions'), findsOneWidget);
    expect(find.text('Temporary files'), findsOneWidget);
    expect(find.text('Image memory cache'), findsOneWidget);
    expect(find.text('Preferences, bookmarks and viewing progress'), findsOneWidget);
    expect(find.text('Clear'), findsNWidgets(2));

    await tester.tap(find.widgetWithText(TextButton, 'Clear').first);
    await tester.pumpAndSettle();
    expect(find.text('Clear temporary files?'), findsOneWidget);
    expect(find.textContaining('Bookmarks'), findsOneWidget);

    await tester.tap(find.text('Clear').last);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(await File('${temporary.path}/cache.tmp').exists(), isFalse);
    expect(await File('${support.path}/kyounime.db').exists(), isTrue);
    expect(await File('${extension.path}/main.js').exists(), isTrue);

    await support.delete(recursive: true);
    await temporary.delete(recursive: true);
  });
}
