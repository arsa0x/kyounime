import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';

abstract class AnimeContract {
  AnimeSourceKind get source;
}

abstract interface class AnimeSearchContract {
  Future<AnimePage> search(String query, {int page = 1});
}

abstract interface class AnimeDetailContract {
  Future<AnimeDetail> detail(AnimeSummary item);
}

abstract interface class TrendingAnimeContract {
  Future<AnimePage> trending({int page = 1});
}

abstract interface class OngoingAnimeContract {
  Future<AnimePage> ongoing({int page = 1});
}

abstract interface class PopularAnimeContract {
  Future<AnimePage> popular({int page = 1});
}

abstract interface class CompleteAnimeContract {
  Future<AnimePage> complete({int page = 1});
}
