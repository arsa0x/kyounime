class VideoSource {
  final String url;
  final VideoFormat format;
  final List<VideoQuality> qualities;

  const VideoSource({
    required this.url,
    required this.format,

    this.qualities = const [],
  });
}

enum VideoFormat { hls, mp4, dash }

class VideoQuality {
  final String label;
  final String url;

  const VideoQuality({required this.label, required this.url});
}
