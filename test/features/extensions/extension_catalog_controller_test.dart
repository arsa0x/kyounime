import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/extensions/catalog/extension_catalog_controller.dart';
import 'package:kyounime/features/extensions/catalog/extension_catalog_gateway.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ExtensionCatalogController', () {
    late _FakeGateway gateway;
    late ExtensionCatalogController controller;

    setUp(() {
      gateway = _FakeGateway();
      controller = ExtensionCatalogController(gateway: gateway);
    });

    test('loads the listing and skipped count', () async {
      gateway.listing = rust.CatalogListing(
        extensions: [_entry('alpha')],
        skipped: 2,
      );

      await controller.load();

      expect(controller.extensions.value.single.id, 'alpha');
      expect(controller.skipped.value, 2);
      expect(controller.error.value, isNull);
      expect(controller.isLoading.value, isFalse);
    });

    test('exposes load errors', () async {
      gateway.loadError = StateError('offline');

      await controller.load();

      expect(controller.error.value, isA<StateError>());
      expect(controller.isLoading.value, isFalse);
    });

    test('install marks the entry installed and reports it', () async {
      gateway.listing = rust.CatalogListing(
        extensions: [_entry('alpha'), _entry('beta')],
        skipped: 0,
      );
      await controller.load();

      final result = await controller.install(controller.extensions.value[0]);

      expect(result, isNotNull);
      expect(gateway.installed, ['alpha']);
      expect(controller.notice.value, contains('Installed alpha'));
      expect(controller.extensions.value[0].installedVersion, '1.0.0');
      expect(controller.extensions.value[1].installedVersion, isNull);
      expect(controller.changedInstalled, isTrue);
      expect(controller.installingId.value, isNull);
    });

    test('a failed install keeps state and exposes the error', () async {
      gateway.listing = rust.CatalogListing(
        extensions: [_entry('alpha')],
        skipped: 0,
      );
      gateway.installError = StateError('checksum');
      await controller.load();

      final result = await controller.install(controller.extensions.value[0]);

      expect(result, isNull);
      expect(controller.error.value, isA<StateError>());
      expect(controller.extensions.value[0].installedVersion, isNull);
      expect(controller.changedInstalled, isFalse);
      expect(controller.installingId.value, isNull);
    });
  });
}

rust.CatalogExtension _entry(String id) => rust.CatalogExtension(
  id: id,
  name: id,
  version: '1.0.0',
  description: '',
  contentKinds: const [],
  capabilities: const [],
  maintainers: const [],
  updateAvailable: false,
  compatible: true,
);

final class _FakeGateway implements ExtensionCatalogGateway {
  rust.CatalogListing listing = const rust.CatalogListing(
    extensions: [],
    skipped: 0,
  );
  Object? loadError;
  Object? installError;
  final installed = <String>[];

  @override
  Future<rust.CatalogListing> fetchCatalog() async {
    if (loadError case final error?) throw error;
    return listing;
  }

  @override
  Future<rust.InstallResult> install(String id) async {
    if (installError case final error?) throw error;
    installed.add(id);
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
