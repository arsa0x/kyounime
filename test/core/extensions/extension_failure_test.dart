import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/extension_failure.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ExtensionFailure', () {
    test('preserves structured Rust error information', () {
      final failure = ExtensionFailure.fromRust(
        const rust.ExtensionError(
          kind: rust.ErrorKind.invalidResult,
          message: 'The extension returned an invalid result.',
          extensionId: 'example.source',
        ),
      );

      expect(failure.kind, rust.ErrorKind.invalidResult);
      expect(failure.message, 'The extension returned an invalid result.');
      expect(failure.extensionId, 'example.source');
      expect(
        failure.toString(),
        '[example.source] The extension returned an invalid result.',
      );
    });

    test('formats errors without an extension id', () {
      const failure = ExtensionFailure(
        kind: rust.ErrorKind.notInitialized,
        message: 'ExtensionService.initialize() must be called first.',
      );

      expect(failure.toString(), failure.message);
      expect(failure.extensionId, isNull);
    });
  });
}
