import 'dart:convert';
import 'dart:io';

/// A text file inside an installed extension that can be opened by the editor.
final class ExtensionFileEntry {
  const ExtensionFileEntry({
    required this.path,
    required this.size,
    required this.isEntryPoint,
  });

  /// Path relative to the extension directory, using forward slashes.
  final String path;
  final int size;
  final bool isEntryPoint;
}

/// Restricted filesystem access for the in-app extension editor.
///
/// Only regular text files inside an extension's private directory are
/// exposed. Path traversal and symbolic links are rejected.
final class ExtensionWorkspace {
  ExtensionWorkspace(this._root);

  final Directory _root;

  static const maxEditableFileBytes = 1024 * 1024;
  static const _editableExtensions = {
    '.js',
    '.mjs',
    '.ts',
    '.json',
    '.txt',
    '.md',
    '.html',
    '.css',
    '.xml',
    '.yaml',
    '.yml',
  };

  Future<List<ExtensionFileEntry>> listFiles(String extensionId) async {
    final directory = await _extensionDirectory(extensionId);
    final manifest = await _readManifest(directory);
    final files = <ExtensionFileEntry>[];

    Future<void> visit(Directory current, String prefix) async {
      await for (final entity in current.list(followLinks: false)) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (name.startsWith('.')) continue;

        final relative = prefix.isEmpty ? name : '$prefix/$name';
        final type = await FileSystemEntity.type(
          entity.path,
          followLinks: false,
        );

        if (type == FileSystemEntityType.directory) {
          await visit(Directory(entity.path), relative);
        } else if (type == FileSystemEntityType.file && _isEditable(relative)) {
          final file = File(entity.path);
          final size = await file.length();
          if (size <= maxEditableFileBytes) {
            files.add(
              ExtensionFileEntry(
                path: relative,
                size: size,
                isEntryPoint: relative == manifest['entry'],
              ),
            );
          }
        }
      }
    }

    await visit(directory, '');
    if (!files.any((file) => file.path == 'manifest.json')) {
      files.add(
        const ExtensionFileEntry(
          path: 'manifest.json',
          size: 0,
          isEntryPoint: false,
        ),
      );
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return List.unmodifiable(files);
  }

  Future<String> readFile(String extensionId, String relativePath) async {
    final file = await _resolveFile(extensionId, relativePath);
    if (!await file.exists()) return '';
    final size = await file.length();
    if (size > maxEditableFileBytes) {
      throw StateError('This file is larger than the 1 MiB editor limit.');
    }
    return file.readAsString();
  }

  Future<void> writeFile(
    String extensionId,
    String relativePath,
    String contents,
  ) async {
    final file = await _resolveFile(extensionId, relativePath);
    if (relativePath == 'manifest.json') {
      try {
        final decoded = jsonDecode(contents);
        if (decoded is Map && decoded['id'] != extensionId) {
          throw StateError(
            'The manifest id must remain "$extensionId" because it is the extension folder name.',
          );
        }
      } on FormatException {
        // Allow temporarily invalid JSON so it can be edited and repaired.
      }
    }
    final exists = await file.exists();
    if ((exists && await file.length() > maxEditableFileBytes) ||
        utf8.encode(contents).length > maxEditableFileBytes ||
        (relativePath == 'manifest.json' &&
            utf8.encode(contents).length > 64 * 1024)) {
      throw StateError(
        'Files edited in the app must be at most 1 MiB (manifest.json: 64 KiB).',
      );
    }

    final temporary = File(
      '${file.path}.kyounime-${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temporary.writeAsString(contents, flush: true);
      await temporary.rename(file.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  Future<File> _resolveFile(String extensionId, String relativePath) async {
    final directory = await _extensionDirectory(extensionId);
    final parts = _validateRelativePath(relativePath);
    var current = directory.path;

    for (var index = 0; index < parts.length; index++) {
      current = '$current${Platform.pathSeparator}${parts[index]}';
      final type = await FileSystemEntity.type(current, followLinks: false);
      if (type == FileSystemEntityType.link) {
        throw StateError('Symbolic links cannot be edited.');
      }
      if (index < parts.length - 1 && type != FileSystemEntityType.directory) {
        throw StateError('The selected file path is invalid.');
      }
    }

    final finalType = await FileSystemEntity.type(current, followLinks: false);
    final canCreateManifest =
        relativePath == 'manifest.json' &&
        finalType == FileSystemEntityType.notFound;
    if (finalType != FileSystemEntityType.file && !canCreateManifest) {
      throw StateError(
        'The selected file does not exist or is not a regular file.',
      );
    }
    if (!_isEditable(relativePath)) {
      throw StateError('This file type is not supported by the editor.');
    }
    return File(current);
  }

  Future<Directory> _extensionDirectory(String extensionId) async {
    if (!RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$').hasMatch(extensionId) ||
        extensionId.endsWith('.')) {
      throw ArgumentError.value(
        extensionId,
        'extensionId',
        'Invalid extension id.',
      );
    }

    final root = await _root.resolveSymbolicLinks();
    final path = '$root${Platform.pathSeparator}$extensionId';
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw StateError('Extension directory not found.');
    }
    return Directory(path);
  }

  Future<Map<String, dynamic>> _readManifest(Directory directory) async {
    final manifest = File(
      '${directory.path}${Platform.pathSeparator}manifest.json',
    );
    final type = await FileSystemEntity.type(manifest.path, followLinks: false);
    if (type != FileSystemEntityType.file) return <String, dynamic>{};
    final json = await manifest.readAsString();
    try {
      final decoded = jsonDecode(json);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      // Keep manifest.json editable even when it is malformed, so users can
      // repair a broken extension from inside the app.
      return <String, dynamic>{};
    }
  }

  List<String> _validateRelativePath(String path) {
    if (path.isEmpty ||
        path.startsWith('/') ||
        path.startsWith(r'\\') ||
        path.contains(':') ||
        path.contains('\u0000')) {
      throw ArgumentError.value(path, 'relativePath', 'Invalid relative path.');
    }

    final parts = path.split(RegExp(r'[/\\]'));
    if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw ArgumentError.value(path, 'relativePath', 'Invalid relative path.');
    }
    return parts;
  }

  bool _isEditable(String path) {
    final lower = path.toLowerCase();
    return _editableExtensions.any(lower.endsWith);
  }
}
