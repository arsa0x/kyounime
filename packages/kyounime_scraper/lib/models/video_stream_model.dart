class VideoStreamModel {
  final String url;
  final Map<String, String> headers;

  const VideoStreamModel({required this.url, this.headers = const {}});
}
