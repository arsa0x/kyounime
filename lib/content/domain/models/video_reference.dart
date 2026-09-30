enum VideoReferenceKind { auto, page, direct }

class VideoReference {
  final Uri url;
  final String? label;
  final VideoReferenceKind kind;
  final Map<String, String> headers;

  const VideoReference({
    required this.url,
    this.label,
    this.kind = VideoReferenceKind.auto,
    this.headers = const {},
  });

  @override
  String toString() {
    return 'VideoReference('
        'url: $url, '
        'label: $label, '
        'kind: $kind'
        ')';
  }
}
