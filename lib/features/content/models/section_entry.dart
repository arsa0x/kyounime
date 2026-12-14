import 'package:kyounime/src/rust/api/types.dart' as rust;

/// A content item together with the installed source that provided it.
final class SectionEntry {
  const SectionEntry({required this.extension, required this.content});

  final rust.ExtensionInfo extension;
  final rust.ContentSummary content;
}
