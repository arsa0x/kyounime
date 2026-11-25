import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'extension_service.dart';
import 'extension_workspace.dart';

/// App-facing editor operations for files belonging to installed extensions.
final class ExtensionEditorService {
  ExtensionEditorService({
    ExtensionWorkspace? workspace,
    Future<Directory> Function()? supportDirectoryProvider,
  }) : _workspace = workspace,
       _supportDirectoryProvider =
           supportDirectoryProvider ?? getApplicationSupportDirectory;

  final ExtensionWorkspace? _workspace;
  final Future<Directory> Function() _supportDirectoryProvider;
  ExtensionWorkspace? _resolvedWorkspace;

  Future<ExtensionWorkspace> get _files async {
    final existing = _workspace ?? _resolvedWorkspace;
    if (existing != null) return existing;

    final support = await _supportDirectoryProvider();
    final root = Directory(
      '${support.path}${Platform.pathSeparator}extensions',
    );
    final resolved = ExtensionWorkspace(root);
    _resolvedWorkspace = resolved;
    return resolved;
  }

  Future<List<ExtensionFileEntry>> listFiles(String extensionId) async {
    return (await _files).listFiles(extensionId);
  }

  Future<String> readFile(String extensionId, String path) async {
    return (await _files).readFile(extensionId, path);
  }

  /// Saves a text file and asks the Rust manager to rebuild its registry.
  ///
  /// Rescanning also drops live JS runtimes, so the next invocation starts
  /// with the newly saved source code.
  Future<void> writeFile(
    String extensionId,
    String path,
    String contents,
  ) async {
    await (await _files).writeFile(extensionId, path, contents);
    await ExtensionService.instance.rescanExtensions();
  }
}
