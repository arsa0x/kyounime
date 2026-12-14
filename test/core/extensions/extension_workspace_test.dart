import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/core/extensions/extension_workspace.dart';

void main() {
  late Directory root;
  late Directory extensionDirectory;
  late ExtensionWorkspace workspace;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('kyounime-workspace-');
    extensionDirectory = Directory(
      '${root.path}${Platform.pathSeparator}sample',
    );
    await extensionDirectory.create();
    await File(
      '${extensionDirectory.path}${Platform.pathSeparator}manifest.json',
    ).writeAsString('''
{
  "id": "sample",
  "name": "Sample",
  "version": "1.0.0",
  "api_version": 1,
  "content_types": ["anime"],
  "entry": "src/index.js",
  "capabilities": ["ongoing"]
}
''');
    await Directory('${extensionDirectory.path}${Platform.pathSeparator}src')
        .create();
    await File(
      '${extensionDirectory.path}${Platform.pathSeparator}src${Platform.pathSeparator}index.js',
    ).writeAsString('export async function ongoing() {}');
    await File('${extensionDirectory.path}${Platform.pathSeparator}README.md')
        .writeAsString('# Sample');
    await File('${extensionDirectory.path}${Platform.pathSeparator}image.png')
        .writeAsBytes([1, 2, 3]);
    workspace = ExtensionWorkspace(root);
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  test('lists supported text files and marks the entry point', () async {
    final files = await workspace.listFiles('sample');

    expect(files.map((file) => file.path), [
      'README.md',
      'manifest.json',
      'src/index.js',
    ]);
    expect(
      files.singleWhere((file) => file.path == 'src/index.js').isEntryPoint,
      isTrue,
    );
  });

  test('reads and writes a file', () async {
    final contents = await workspace.readFile('sample', 'src/index.js');
    expect(contents, contains('ongoing'));

    await workspace.writeFile(
      'sample',
      'src/index.js',
      'export const ok = true;',
    );

    expect(
      await File(
        '${extensionDirectory.path}${Platform.pathSeparator}src${Platform.pathSeparator}index.js',
      ).readAsString(),
      'export const ok = true;',
    );
  });

  test('rejects traversal and unsupported file types', () async {
    await expectLater(
      workspace.readFile('sample', '../outside.js'),
      throwsArgumentError,
    );
    await expectLater(
      workspace.readFile('sample', 'image.png'),
      throwsStateError,
    );
  });

  test('keeps a malformed manifest editable for repair', () async {
    final manifest = File(
      '${extensionDirectory.path}${Platform.pathSeparator}manifest.json',
    );
    await manifest.writeAsString('{ invalid json');
    final files = await workspace.listFiles('sample');

    expect(files.any((file) => file.path == 'manifest.json'), isTrue);
    expect(
      await workspace.readFile('sample', 'manifest.json'),
      '{ invalid json',
    );
  });

  test('can recreate a missing manifest', () async {
    final manifest = File(
      '${extensionDirectory.path}${Platform.pathSeparator}manifest.json',
    );
    await manifest.delete();

    final files = await workspace.listFiles('sample');
    expect(files.any((file) => file.path == 'manifest.json'), isTrue);
    expect(await workspace.readFile('sample', 'manifest.json'), '');

    await workspace.writeFile(
      'sample',
      'manifest.json',
      '{"id":"sample","name":"Sample"}',
    );
    expect(await manifest.readAsString(), '{"id":"sample","name":"Sample"}');
  });

  test('prevents changing the extension folder identity', () async {
    await expectLater(
      workspace.writeFile('sample', 'manifest.json', '{"id":"different-id"}'),
      throwsStateError,
    );
  });

  test('rejects invalid extension ids and oversized files', () async {
    await expectLater(workspace.listFiles('../sample'), throwsArgumentError);

    final large = 'x' * (ExtensionWorkspace.maxEditableFileBytes + 1);
    await expectLater(
      workspace.writeFile('sample', 'src/index.js', large),
      throwsStateError,
    );
  });
}
