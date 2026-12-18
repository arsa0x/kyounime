import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/sources/manager/extension_controller.dart';
import 'package:kyounime/features/sources/manager/extension_manager_gateway.dart';
import 'package:kyounime/features/sources/manager/extension_package_picker.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;

void main() {
  group('ExtensionManagerController', () {
    late _FakeGateway gateway;
    late _FakePackagePicker picker;
    late ExtensionManagerController controller;

    setUp(() {
      gateway = _FakeGateway();
      picker = _FakePackagePicker();
      controller = ExtensionManagerController(
        gateway: gateway,
        packagePicker: picker,
      );
    });

    test('loads installed and broken extensions', () async {
      gateway.installed = [_extension('alpha')];
      gateway.broken = [
        const rust.BrokenExtensionInfo(
          folder: 'broken-source',
          error: 'Invalid manifest',
        ),
      ];

      await controller.refresh();

      expect(controller.extensions.value.single.id, 'alpha');
      expect(controller.brokenExtensions.value.single.folder, 'broken-source');
      expect(controller.error.value, isNull);
      expect(controller.isLoading.value, isFalse);
    });

    test('installs a package using its local path', () async {
      final extension = _extension('alpha');
      picker.package = const ExtensionPackage(
        name: 'alpha.zip',
        path: '/tmp/alpha.zip',
      );
      gateway.installResult = rust.InstallResult(
        extension_: extension,
        previousVersion: null,
      );

      final result = await controller.installFromFile();

      expect(result?.extension_.id, 'alpha');
      expect(gateway.installedPath, '/tmp/alpha.zip');
      expect(gateway.installedBytes, isNull);
      expect(controller.notice.value, contains('Installed alpha'));
      expect(gateway.listCalls, greaterThan(0));
      expect(controller.isInstalling.value, isFalse);
    });

    test('installs package bytes when no local path is available', () async {
      picker.package = const ExtensionPackage(
        name: 'alpha.zip',
        bytes: [1, 2, 3],
      );
      gateway.installResult = rust.InstallResult(
        extension_: _extension('alpha'),
        previousVersion: null,
      );

      final result = await controller.installFromFile();

      expect(result, isNotNull);
      expect(gateway.installedBytes, [1, 2, 3]);
      expect(gateway.installedPath, isNull);
    });

    test('does nothing when the picker is cancelled', () async {
      picker.package = null;

      final result = await controller.installFromFile();

      expect(result, isNull);
      expect(gateway.installedBytes, isNull);
      expect(gateway.installedPath, isNull);
      expect(controller.error.value, isNull);
      expect(controller.isInstalling.value, isFalse);
    });

    test('preserves update information in the notice', () async {
      picker.package = const ExtensionPackage(name: 'alpha.zip', bytes: [1]);
      gateway.installResult = rust.InstallResult(
        extension_: _extension('alpha', version: '2.0.0'),
        previousVersion: '1.0.0',
      );

      await controller.installFromFile();

      expect(controller.notice.value, contains('from 1.0.0 to 2.0.0'));
    });

    test('captures installation errors and resets loading state', () async {
      picker.package = const ExtensionPackage(name: 'invalid.zip', bytes: [1]);
      gateway.installError = StateError('Invalid package');

      final result = await controller.installFromFile();

      expect(result, isNull);
      expect(controller.error.value, isA<StateError>());
      expect(controller.isInstalling.value, isFalse);
    });

    test('uninstalls an extension and refreshes the registry', () async {
      gateway.installed = [_extension('alpha')];

      await controller.refresh();
      await controller.uninstall('alpha');

      expect(gateway.uninstalledIds, ['alpha']);
      expect(controller.notice.value, contains('uninstalled'));
      expect(controller.uninstallingExtensionId.value, isNull);
    });

    test('enables and disables an installed extension', () async {
      gateway.installed = [_extension('alpha')];
      await controller.refresh();

      await controller.setEnabled('alpha', false);
      expect(controller.isEnabled('alpha'), isFalse);
      expect(controller.notice.value, contains('disabled'));

      await controller.setEnabled('alpha', true);
      expect(controller.isEnabled('alpha'), isTrue);
      expect(controller.notice.value, contains('enabled'));
    });

    test('rescans the registry before refreshing it', () async {
      await controller.rescan();

      expect(gateway.rescanCalls, 1);
      expect(gateway.listCalls, greaterThan(0));
      expect(controller.notice.value, 'Extension registry refreshed.');
    });

    test('captures refresh errors', () async {
      gateway.listError = StateError('Registry unavailable');

      await controller.refresh();

      expect(controller.error.value, isA<StateError>());
      expect(controller.isLoading.value, isFalse);
    });
  });
}

rust.ExtensionInfo _extension(String id, {String version = '1.0.0'}) {
  return rust.ExtensionInfo(
    id: id,
    name: id,
    version: version,
    contentKinds: const [rust.ContentKind.anime],
    capabilities: const [rust.CapabilityKind.search],
    allowedOrigins: const [],
  );
}

final class _FakePackagePicker implements ExtensionPackagePicker {
  ExtensionPackage? package;

  @override
  Future<ExtensionPackage?> pickPackage() async => package;
}

final class _FakeGateway implements ExtensionManagerGateway {
  List<rust.ExtensionInfo> installed = [];
  List<rust.BrokenExtensionInfo> broken = [];
  rust.InstallResult installResult = rust.InstallResult(
    extension_: _extension('default'),
  );

  Object? listError;
  Object? installError;
  String? installedPath;
  List<int>? installedBytes;
  final List<String> uninstalledIds = [];
  int listCalls = 0;
  int rescanCalls = 0;
  final Map<String, bool> enabled = {};

  @override
  Future<List<rust.ExtensionInfo>> listExtensions() async {
    listCalls++;
    if (listError case final error?) throw error;
    return installed;
  }

  @override
  Future<List<rust.BrokenExtensionInfo>> brokenExtensions() async => broken;

  @override
  Future<rust.InstallResult> installExtension(List<int> package) async {
    if (installError case final error?) throw error;
    installedBytes = package;
    return installResult;
  }

  @override
  Future<rust.InstallResult> installExtensionFromFile(String path) async {
    if (installError case final error?) throw error;
    installedPath = path;
    return installResult;
  }

  @override
  bool isExtensionEnabled(String id) => enabled[id] ?? true;

  @override
  Future<void> setExtensionEnabled(String id, bool value) async {
    enabled[id] = value;
  }

  @override
  Future<void> uninstallExtension(String id) async {
    uninstalledIds.add(id);
    installed = installed.where((extension) => extension.id != id).toList();
  }

  @override
  Future<void> rescanExtensions() async {
    rescanCalls++;
  }
}
