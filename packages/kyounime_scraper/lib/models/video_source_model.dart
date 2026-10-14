enum VideoQuality {
  q360,
  q480,
  q720,
  q1080,
  q2k,
  q4k,
  unknown;

  static VideoQuality fromString(String quality) {
    if (quality.contains("360")) {
      return VideoQuality.q360;
    } else if (quality.contains("480")) {
      return VideoQuality.q480;
    } else if (quality.contains("720")) {
      return VideoQuality.q720;
    } else if (quality.contains("1080")) {
      return VideoQuality.q1080;
    } else {
      return VideoQuality.unknown;
    }
  }
}

enum VideoStreamFormat { hls, dash, progressive, unknown }

enum VideoReferenceKind { auto, page, direct }

class VideoSourceModel {
  final String url;
  final String? server;
  final VideoReferenceKind kind;
  final VideoStreamFormat format;
  final VideoQuality quality;
  final dynamic extra;

  const VideoSourceModel({
    required this.url,
    this.server,
    this.quality = VideoQuality.unknown,
    this.kind = VideoReferenceKind.auto,
    this.format = VideoStreamFormat.unknown,
    this.extra,
  });
}
