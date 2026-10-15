import 'package:kyounime_scraper/models/anime_model.dart';
import 'package:kyounime_scraper/models/pagination.dart';
import 'package:kyounime_scraper/models/source_kind.dart';
import 'package:kyounime_scraper/models/video_source_model.dart';
import 'package:kyounime_scraper/models/video_stream_model.dart';
import 'package:kyounime_scraper/video_extractor_registry.dart';

abstract class AnimeContract {
  AnimeSourceKind get source;
  VideoExtractorRegistry get extractors;
}

abstract interface class AnimeSearchContract {
  Future<Pagination<AnimeSummaryModel>> search(
    String query, {
    required int page,
  });
}

abstract interface class AnimeDetailContract {
  Future<AnimeDetailModel> detail(String id);
}

abstract interface class AnimeTrendingContract {
  Future<Pagination<AnimeSummaryModel>> trending({required int page});
}

abstract interface class AnimeOngoingContract {
  Future<Pagination<AnimeSummaryModel>> ongoing({required int page});
}

abstract interface class AnimeCompletedContract {
  Future<Pagination<AnimeSummaryModel>> complete({required int page});
}

abstract interface class AnimeStreamContract {
  Future<AnimeStreamModel> getStreamSources(String id);
  Future<VideoStreamModel> resolveStream({
    required VideoSourceModel streamSource,
    dynamic extra,
  });
}

abstract interface class AnimeDownloadContract {
  Future<void> download(String id);
}
