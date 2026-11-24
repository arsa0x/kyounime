import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('initializes Rust and calls extension manager APIs', (tester) async {
    final service = ExtensionService.instance;

    await service.initialize();

    expect(service.isInitialized, isTrue);
    expect(service.listExtensions(), isA<List<rust.ExtensionInfo>>());
    expect(service.brokenExtensions(), isA<List<rust.BrokenExtensionInfo>>());
    expect(service.runningExtensionCount(), greaterThanOrEqualTo(0));
  });
}
