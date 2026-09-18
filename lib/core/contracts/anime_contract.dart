import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';

abstract class AnimeContract {
  AnimeSourceKind get source;
}

abstract interface class AnimeSearchContract {
  Future<AnimePage<AnimeSummary>> search(String query, {int page = 1});
}

abstract interface class AnimeEpisodeList {
  Future<AnimePage<AnimeEpisode>> episodeList(String id, {required int page});
}

abstract interface class AnimeDetailContract {
  Future<AnimeDetail> detail(String id);
}

abstract interface class TrendingAnimeContract {
  Future<AnimePage<AnimeSummary>> trending({required int page});
}

abstract interface class OngoingAnimeContract {
  Future<AnimePage<AnimeSummary>> ongoing({required int page});
}

abstract interface class CompleteAnimeContract {
  Future<AnimePage<AnimeSummary>> complete({required int page});
}
