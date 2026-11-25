import 'package:kyounime/src/rust/api/types.dart' as rust;

/// Application-level error exposed by the extension service.
///
/// This keeps FRB-specific exception handling at the Rust boundary while
/// preserving the structured error information returned by the core.
class ExtensionFailure implements Exception {
  const ExtensionFailure({
    required this.kind,
    required this.message,
    this.extensionId,
  });

  factory ExtensionFailure.fromRust(rust.ExtensionError error) {
    return ExtensionFailure(
      kind: error.kind,
      message: error.message,
      extensionId: error.extensionId,
    );
  }

  final rust.ErrorKind kind;
  final String message;
  final String? extensionId;

  @override
  String toString() {
    final id = extensionId;
    return id == null ? message : '[$id] $message';
  }
}
