import 'package:collection/collection.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';

class AnimeRepository {
  List<AnimeContract> sources;

  AnimeRepository(this.sources);

  AnimeContract? getSource(AnimeSourceKind kind) {
    return sources.firstWhereOrNull((source) => source.source == kind);
  }

  List<AnimeSourceKind> getSourcesWith<T>() {
    final result = <AnimeSourceKind>[];

    for (final source in sources) {
      if (source is T) {
        result.add(source.source);
      }
    }
    return result;
  }

  List<AnimeSourceKind> getTrendingSources() {
    return getSourcesWith<TrendingAnimeContract>();
  }

  List<AnimeSourceKind> getOngoingSources() {
    return getSourcesWith<OngoingAnimeContract>();
  }

  List<AnimeSourceKind> getComlpeteSources() {
    return getSourcesWith<CompleteAnimeContract>();
  }

  Future<Pagination<AnimeSummary>> trending(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is TrendingAnimeContract) {
      return (provider as TrendingAnimeContract).trending(page: page);
    }
    throw UnsupportedError('Source does not support trending anime');
  }

  Future<Pagination<AnimeSummary>> ongoing(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is OngoingAnimeContract) {
      return (provider as OngoingAnimeContract).ongoing(page: page);
    }
    throw UnsupportedError('Source does not support ongoing anime');
  }

  Future<Pagination<AnimeSummary>> complete(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is CompleteAnimeContract) {
      return (provider as CompleteAnimeContract).complete(page: page);
    }
    throw UnsupportedError('Source does not support complete anime');
  }
}
