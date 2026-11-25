import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('initializes Rust once and calls extension manager APIs', (
    tester,
  ) async {
    final service = ExtensionService.instance;

    final firstInitialization = service.initialize();
    final concurrentInitialization = service.initialize();

    expect(service.status, ExtensionServiceStatus.initializing);
    expect(identical(firstInitialization, concurrentInitialization), isTrue);

    await Future.wait([firstInitialization, concurrentInitialization]);

    expect(service.status, ExtensionServiceStatus.initialized);
    expect(service.isInitialized, isTrue);
    expect(service.isInitializing, isFalse);
    expect(service.initializationError, isNull);

    expect(service.listExtensions(), isA<List<rust.ExtensionInfo>>());
    expect(service.brokenExtensions(), isA<List<rust.BrokenExtensionInfo>>());
    expect(service.runningExtensionCount(), greaterThanOrEqualTo(0));
  });
}
