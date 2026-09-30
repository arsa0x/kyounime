class VideoDownload {
  final Uri url;
  final String? fileName;
  final int? size;
  final Map<String, String> headers;

  const VideoDownload({
    required this.url,
    this.fileName,
    this.size,
    this.headers = const {},
  });
  @override
  String toString() {
    return 'VideoReference('
        'url: $url, '
        'fileName: $fileName, '
        'size: $size'
        ')';
  }
}
