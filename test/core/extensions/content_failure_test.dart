import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/core/extensions/extension_failure.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ContentFailure', () {
    test('maps extension network errors to retryable network failures', () {
      final failure = ContentFailure.from(
        const ExtensionFailure(
          kind: rust.ErrorKind.network,
          message: 'request failed: connection refused',
          extensionId: 'alpha',
        ),
        operation: ContentOperation.loadSection,
        sourceName: 'Alpha',
      );

      expect(failure.category, ContentFailureCategory.network);
      expect(failure.retryable, isTrue);
      expect(failure.sourceId, 'alpha');
      expect(failure.sourceName, 'Alpha');
      expect(failure.message, isNot(contains('connection refused')));
      expect(failure.diagnosticSummary, contains('connection refused'));
      expect(failure.diagnosticSummary, contains('load section'));
    });

    test('maps invalid extension results to non-retryable parsing failures', () {
      final failure = ContentFailure.from(
        const ExtensionFailure(
          kind: rust.ErrorKind.invalidResult,
          message: 'expected an object',
          extensionId: 'alpha',
        ),
        operation: ContentOperation.loadDetails,
      );

      expect(failure.category, ContentFailureCategory.parsing);
      expect(failure.retryable, isFalse);
      expect(failure.message, isNot(contains('expected an object')));
    });

    test('explains when a source is disabled', () {
      final failure = ContentFailure.from(
        const ExtensionFailure(
          kind: rust.ErrorKind.disabled,
          message: 'extension alpha is disabled',
          extensionId: 'alpha',
        ),
        operation: ContentOperation.loadSection,
        sourceName: 'Alpha',
      );

      expect(failure.category, ContentFailureCategory.extension);
      expect(failure.retryable, isFalse);
      expect(failure.message, contains('Enable it in Extensions'));
      expect(failure.sourceLabel, 'Alpha');
    });

    test('maps script errors to extension failures without raw messages', () {
      final failure = ContentFailure.from(
        const ExtensionFailure(
          kind: rust.ErrorKind.script,
          message: 'TypeError: internal script details',
          extensionId: 'alpha',
        ),
        operation: ContentOperation.search,
      );

      expect(failure.category, ContentFailureCategory.extension);
      expect(failure.retryable, isFalse);
      expect(failure.message, isNot(contains('TypeError')));
    });

    test('keeps extension timeouts retryable and distinct from network errors', () {
      final failure = ContentFailure.from(
        const ExtensionFailure(
          kind: rust.ErrorKind.timeout,
          message: 'extension call timed out',
          extensionId: 'alpha',
        ),
        operation: ContentOperation.loadDetails,
      );

      expect(failure.category, ContentFailureCategory.extension);
      expect(failure.retryable, isTrue);
      expect(failure.message, contains('too long to respond'));
    });

    test('maps socket failures to retryable network failures', () {
      final failure = ContentFailure.from(
        const SocketException('host lookup failed'),
        operation: ContentOperation.resolveMedia,
      );

      expect(failure.category, ContentFailureCategory.network);
      expect(failure.retryable, isTrue);
    });

    test('maps unexpected failures to application failures', () {
      final failure = ContentFailure.from(
        StateError('private implementation detail'),
        operation: ContentOperation.loadMediaSources,
      );

      expect(failure.category, ContentFailureCategory.application);
      expect(failure.retryable, isTrue);
      expect(failure.message, isNot(contains('private implementation')));
    });
  });
}
