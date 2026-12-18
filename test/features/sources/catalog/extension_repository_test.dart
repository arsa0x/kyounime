import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/sources/catalog/extension_repository.dart';

void main() {
  group('ExtensionRepository', () {
    test('normalizes trailing slashes from HTTPS URLs', () {
      expect(
        ExtensionRepository.normalizeUrl(' https://example.com/catalog.json/// '),
        'https://example.com/catalog.json',
      );
    });

    test('rejects insecure and malformed URLs', () {
      expect(
        () => ExtensionRepository.normalizeUrl('http://example.com/catalog.json'),
        throwsFormatException,
      );
      expect(
        () => ExtensionRepository.normalizeUrl('file:///tmp/catalog.json'),
        throwsFormatException,
      );
    });

    test('decodes repositories and removes duplicate URLs', () {
      final repositories = ExtensionRepository.decodeList(
        '[{"name":"One","url":"https://example.com/catalog.json/"},'
        '{"name":"Duplicate","url":"https://example.com/catalog.json"}]',
      );

      expect(repositories, hasLength(1));
      expect(repositories.single.name, 'One');
      expect(repositories.single.url, 'https://example.com/catalog.json');
    });

    test('rejects invalid repository entries', () {
      expect(
        () => ExtensionRepository.decodeList('[{"name":"","url":"https://example.com"}]'),
        throwsFormatException,
      );
    });
  });
}
