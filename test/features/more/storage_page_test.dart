import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/storage/storage_service.dart';
import 'package:kyounime/features/more/storage_page.dart';
import 'package:kyounime/shared/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

class _FakeStorageService extends StorageService {
  _FakeStorageService()
    : super(imageCache: ImageCache());

  bool temporaryCacheCleared = false;
  bool imageCacheCleared = false;

  @override
  Future<StorageUsage> getUsage() async => const StorageUsage(
    databaseBytes: 3,
    extensionBytes: 18,
    temporaryBytes: 5,
    imageCacheBytes: 1024,
    imageCacheEntries: 2,
  );

  @override
  Future<void> clearTemporaryCache() async {
    temporaryCacheCleared = true;
  }

  @override
  void clearImageCache() {
    imageCacheCleared = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows storage categories and keeps persistent data read-only', (
    tester,
  ) async {
    final service = _FakeStorageService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: StoragePage(service: service),
      ),
    );
    // The fake service completes without real filesystem I/O.
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();

    expect(service.temporaryCacheCleared, isTrue);
    expect(service.imageCacheCleared, isFalse);
    expect(find.text('Temporary files cleared.'), findsOneWidget);
  });
}
