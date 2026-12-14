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

  factory ContentProgress.fromJson(Map<String, dynamic> json) {
    return ContentProgress(
      extensionId: json['extensionId'] as String,
      contentId: json['contentId'] as String,
      entryId: json['entryId'] as String,
      kind: ProgressKind.values.byName(json['kind'] as String),
      contentTitle: json['contentTitle'] as String? ?? '',
      entryTitle: json['entryTitle'] as String? ?? '',
      positionMs: json['positionMs'] as int? ?? 0,
      durationMs: json['durationMs'] as int? ?? 0,
      scrollOffset: (json['scrollOffset'] as num?)?.toDouble() ?? 0,
      isCompleted: json['isCompleted'] as bool? ?? false,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Map<String, Object?> toJson() => {
    'extensionId': extensionId,
    'contentId': contentId,
    'entryId': entryId,
    'kind': kind.name,
    'contentTitle': contentTitle,
    'entryTitle': entryTitle,
    'positionMs': positionMs,
    'durationMs': durationMs,
    'scrollOffset': scrollOffset,
    'isCompleted': isCompleted,
    'updatedAt': updatedAt.toIso8601String(),
  };
}
