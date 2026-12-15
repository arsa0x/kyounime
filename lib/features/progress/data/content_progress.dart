enum ProgressKind { watch, read }

class ContentProgress {
  const ContentProgress({
    required this.extensionId,
    required this.contentId,
    required this.entryId,
    required this.kind,
    required this.contentTitle,
    required this.entryTitle,
    required this.updatedAt,
    this.positionMs = 0,
    this.durationMs = 0,
    this.scrollOffset = 0,
    this.isCompleted = false,
  });

  final String extensionId;
  final String contentId;
  final String entryId;
  final ProgressKind kind;
  final String contentTitle;
  final String entryTitle;
  final int positionMs;
  final int durationMs;
  final double scrollOffset;
  final bool isCompleted;
  final DateTime updatedAt;

  String get key => [
    extensionId,
    contentId,
    entryId,
    kind.name,
  ].map(Uri.encodeComponent).join('/');
}
