import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/shared/widgets/extension_image.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ExtensionImage', () {
    testWidgets('shows the default fallback when image loading fails', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 160,
              child: ExtensionImage(
                extensionId: 'test-extension',
                url: 'file:///unsupported/image.png',
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();

      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    });

    testWidgets('keeps a caller-provided error builder', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 120,
              height: 160,
              child: ExtensionImage(
                extensionId: 'test-extension',
                url: 'file:///unsupported/image.png',
                errorBuilder: (_, _, _) => const Text('Custom image error'),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();

      expect(find.text('Custom image error'), findsOneWidget);
      expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
    });
  });
}
