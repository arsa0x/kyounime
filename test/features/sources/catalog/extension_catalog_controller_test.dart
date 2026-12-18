import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/sources/catalog/extension_catalog_controller.dart';
import 'package:kyounime/features/sources/catalog/extension_catalog_gateway.dart';
import 'package:kyounime/features/sources/catalog/extension_repository.dart';
import 'package:kyounime/features/sources/catalog/extension_repository_store.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ExtensionCatalogController', () {
    late _FakeGateway gateway;
    late _FakeRepositories repositories;
    late ExtensionCatalogController controller;

    setUp(() {
      gateway = _FakeGateway();
      repositories = _FakeRepositories();
      controller = ExtensionCatalogController(
        gateway: gateway,
        repositories: repositories,
      );
    });

    test('loads entries from every configured repository', () async {
      gateway.listings['https://one.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha')],
        skipped: 1,
      );
      gateway.listings['https://two.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('beta')],
        skipped: 2,
      );

      await controller.load();

      expect(controller.extensions.value.map((entry) => entry.id), ['alpha', 'beta']);
      expect(controller.skipped.value, 3);
      expect(controller.repositoryNameFor('alpha'), 'One');
      expect(controller.repositoryNameFor('beta'), 'Two');
    });

    test('collapses duplicate ids and keeps the saved repository origin', () async {
      gateway.listings['https://one.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha', version: '1.0.0')],
        skipped: 0,
      );
      gateway.listings['https://two.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha', version: '2.0.0')],
        skipped: 0,
      );
      repositories.origins['alpha'] = 'https://two.example/catalog.json';

      await controller.load();

      expect(controller.extensions.value, hasLength(1));
      expect(controller.extensions.value.single.version, '2.0.0');
      expect(controller.repositoryNameFor('alpha'), 'Two');
      expect(controller.repositoryCountFor('alpha'), 2);
    });

    test('first configured repository wins when no origin is saved', () async {
      gateway.listings['https://one.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha', version: '1.0.0')],
        skipped: 0,
      );
      gateway.listings['https://two.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha', version: '2.0.0')],
        skipped: 0,
      );

      await controller.load();

      expect(controller.extensions.value.single.version, '1.0.0');
      expect(controller.repositoryNameFor('alpha'), 'One');
    });

    test('lets the user choose between repositories publishing the same id', () async {
      gateway.listings['https://one.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha', version: '1.0.0')],
        skipped: 0,
      );
      gateway.listings['https://two.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha', version: '2.0.0')],
        skipped: 0,
      );

      await controller.load();
      controller.selectRepository('alpha', 'https://two.example/catalog.json');

      expect(controller.extensions.value.single.version, '2.0.0');
      expect(controller.repositoryNameFor('alpha'), 'Two');
      final result = await controller.install(controller.extensions.value.single);
      expect(result, isNotNull);
      expect(gateway.installUrls, ['https://two.example/catalog.json']);
    });

    test('installs from the selected repository and persists its origin', () async {
      gateway.listings['https://one.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha')],
        skipped: 0,
      );
      await controller.load();

      final result = await controller.install(controller.extensions.value.single);

      expect(result, isNotNull);
      expect(gateway.installedIds, ['alpha']);
      expect(gateway.installUrls, ['https://one.example/catalog.json']);
      expect(repositories.origins['alpha'], 'https://one.example/catalog.json');
      expect(controller.notice.value, contains('Installed alpha'));
      expect(controller.extensions.value.single.installedVersion, '1.0.0');
      expect(controller.changedInstalled, isTrue);
    });

    test('exposes load errors without leaving loading state active', () async {
      gateway.fetchError = StateError('offline');

      await controller.load();

      expect(controller.error.value, isA<StateError>());
      expect(controller.isLoading.value, isFalse);
    });

    test('captures installation errors', () async {
      gateway.listings['https://one.example/catalog.json'] = rust.CatalogListing(
        extensions: [_entry('alpha')],
        skipped: 0,
      );
      gateway.installError = StateError('checksum');
      await controller.load();

      final result = await controller.install(controller.extensions.value.single);

      expect(result, isNull);
      expect(controller.error.value, isA<StateError>());
      expect(controller.changedInstalled, isFalse);
      expect(controller.installingId.value, isNull);
    });

    test('adds and removes repositories through the repository gateway', () async {
      await controller.addRepository(name: 'Three', url: 'https://three.example/catalog.json');
      expect(repositories.items.map((item) => item.name), ['One', 'Two', 'Three']);

      await controller.removeRepository('https://two.example/catalog.json');
      expect(repositories.items.map((item) => item.name), ['One', 'Three']);
    });
  });
}

rust.CatalogExtension _entry(String id, {String version = '1.0.0'}) =>
    rust.CatalogExtension(
      id: id,
      name: id,
      version: version,
      description: '',
      contentKinds: const [],
      capabilities: const [],
      maintainers: const [],
      updateAvailable: false,
      compatible: true,
    );

final class _FakeGateway implements ExtensionCatalogGateway {
  final Map<String, rust.CatalogListing> listings = {};
  Object? fetchError;
  Object? installError;
  final installedIds = <String>[];
  final installUrls = <String?>[];

  @override
  Future<rust.CatalogListing> fetchCatalog({String? catalogUrl}) async {
    if (fetchError case final error?) throw error;
    return listings[catalogUrl] ?? const rust.CatalogListing(extensions: [], skipped: 0);
  }

  @override
  Future<rust.InstallResult> install(String id, {String? catalogUrl}) async {
    if (installError case final error?) throw error;
    installedIds.add(id);
    installUrls.add(catalogUrl);
    return rust.InstallResult(
      extension_: rust.ExtensionInfo(
        id: id,
        name: id,
        version: '1.0.0',
        contentKinds: const [],
        capabilities: const [],
        allowedOrigins: const [],
      ),
    );
  }
}

final class _FakeRepositories implements ExtensionRepositoryGateway {
  List<ExtensionRepository> items = [
    const ExtensionRepository(name: 'One', url: 'https://one.example/catalog.json'),
    const ExtensionRepository(name: 'Two', url: 'https://two.example/catalog.json'),
  ];
  final Map<String, String> origins = {};

  @override
  Future<List<ExtensionRepository>> load() async => List.unmodifiable(items);

  @override
  Future<Map<String, String>> loadOrigins() async => Map.unmodifiable(origins);

  @override
  Future<void> setOrigin(String extensionId, String repositoryUrl) async {
    origins[extensionId] = repositoryUrl;
  }

  @override
  Future<void> removeOrigin(String extensionId) async {
    origins.remove(extensionId);
  }

  @override
  Future<List<ExtensionRepository>> add({required String name, required String url}) async {
    items = [...items, ExtensionRepository(name: name, url: url)];
    return items;
  }

  @override
  Future<List<ExtensionRepository>> remove(String url) async {
    items = items.where((item) => item.url != url).toList();
    return items;
  }
}
