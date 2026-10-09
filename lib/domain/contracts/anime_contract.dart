import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/pagination.dart';
import 'package:kyounime/domain/models/source_kind.dart';

abstract class AnimeContract {
  AnimeSourceKind get source;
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

abstract interface class TrendingAnimeContract {
  Future<Pagination<AnimeSummaryModel>> trending({required int page});
}

abstract interface class OngoingAnimeContract {
  Future<Pagination<AnimeSummaryModel>> ongoing({required int page});
}

abstract interface class CompleteAnimeContract {
  Future<Pagination<AnimeSummaryModel>> complete({required int page});
}
