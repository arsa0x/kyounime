enum VideoStreamFormat { hls, dash, progressive, unknown }

class VideoStream {
  final Uri url;
  final VideoStreamFormat format;
  final String? quality;
  final Map<String, String> headers;

  const VideoStream({
    required this.url,
    required this.format,
    this.quality,
    this.headers = const {},
  });

  @override
  String toString() {
    return 'VideoReference('
        'url: $url, '
        'format: $format, '
        'quality: $quality'
        ')';
  }
}
