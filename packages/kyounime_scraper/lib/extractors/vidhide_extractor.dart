import 'package:kyounime_scraper/kyounime_anime.dart';

class VidhideExtractor implements StreamVideoExtractor {
  @override
  int get priority => throw UnimplementedError();

  @override
  String get id => throw UnimplementedError();

  @override
  Set<String> get domains => throw UnimplementedError();

  @override
  bool get handlesAllHosts => throw UnimplementedError();

  @override
  bool canHandle(VideoSourceModel ref) {
    throw UnimplementedError();
  }

  @override
  Future<VideoStreamModel> extractStream(VideoSourceModel reference) {
    throw UnimplementedError();
  }
}
