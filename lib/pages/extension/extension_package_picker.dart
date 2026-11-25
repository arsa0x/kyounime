import 'package:file_picker/file_picker.dart';

const maxExtensionPackageBytes = 16 * 1024 * 1024;

/// A package selected by the user.
///
/// Prefer [path] when available so the Rust core can read the file directly.
/// [bytes] is the fallback for platforms that do not expose a local path.
class ExtensionPackage {
  const ExtensionPackage({
    required this.name,
    this.path,
    this.bytes,
  });

  final String name;
  final String? path;
  final List<int>? bytes;
}

abstract interface class ExtensionPackagePicker {
  Future<ExtensionPackage?> pickPackage();
}

final class FilePickerExtensionPackagePicker
    implements ExtensionPackagePicker {
  const FilePickerExtensionPackagePicker();

  @override
  Future<ExtensionPackage?> pickPackage() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );

    if (file == null) return null;

    if (!file.name.toLowerCase().endsWith('.zip')) {
      throw const FormatException('Please select a .zip extension package.');
    }

    final path = file.path;
    if (path != null) {
      return ExtensionPackage(name: file.name, path: path);
    }

    final length = file.lengthSync() ?? await file.length();
    if (length != null && length > maxExtensionPackageBytes) {
      throw const FormatException(
        'The extension package exceeds the 16 MiB size limit.',
      );
    }

    return ExtensionPackage(
      name: file.name,
      bytes: await file.readAsBytes(),
    );
  }
}
