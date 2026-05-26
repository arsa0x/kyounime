class AnimeStream {
  final List<VideoSource> sources;

  const AnimeStream({required this.sources});
}

class VideoSource {
  final VideoFormat format;
  final String label;
  final String? provider;
  final String url;
  final VideoQuality quality;

  const VideoSource({
    required this.label,
    required this.url,
    required this.format,
    required this.quality,
    this.provider,
  });
}

enum VideoQuality {
  q360p,
  q480p,
  q720p,
  q1080p,
  q2k,
  q4k,
  unknown;

  static VideoQuality fromString(String quality) {
    if (quality.contains("360")) {
      return VideoQuality.q360p;
    } else if (quality.contains("480")) {
      return VideoQuality.q480p;
    } else if (quality.contains("720")) {
      return VideoQuality.q720p;
    } else if (quality.contains("1080")) {
      return VideoQuality.q1080p;
    } else if (quality.contains("2k")) {
      return VideoQuality.q2k;
    } else if (quality.contains("4k")) {
      return VideoQuality.q4k;
    } else {
      return VideoQuality.unknown;
    }
  }
}

enum VideoFormat {
  hls,
  mp4,
  dash,
  unknown;

  static VideoFormat fromString(String format) {
    if (format.contains(".mp4")) {
      return VideoFormat.mp4;
    } else {
      return VideoFormat.unknown;
    }
  }
}
