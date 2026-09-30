import 'package:kyounime/content/domain/models/anime_model.dart';
import 'package:kyounime/content/domain/models/pagination.dart';
import 'package:kyounime/content/domain/models/source_kind.dart';

abstract class AnimeContract {
  AnimeSourceKind get source;
}

abstract interface class AnimeSearchContract {
  Future<Pagination<AnimeSummary>> search(String query, {int page = 1});
}

abstract interface class AnimeDetailContract {
  Future<AnimeDetail> detail(String id);
}

abstract interface class TrendingAnimeContract {
  Future<Pagination<AnimeSummary>> trending({required int page});
}

abstract interface class OngoingAnimeContract {
  Future<Pagination<AnimeSummary>> ongoing({required int page});
}

abstract interface class CompleteAnimeContract {
  Future<Pagination<AnimeSummary>> complete({required int page});
}
