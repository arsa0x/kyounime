import 'package:collection/collection.dart';
import 'package:kyounime/domain/contracts/anime_contract.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/pagination.dart';
import 'package:kyounime/domain/models/source_kind.dart';

class AnimeRepository {
  final List<AnimeContract> sources;

  const AnimeRepository(this.sources);

  AnimeContract? getSource(AnimeSourceKind kind) =>
      sources.firstWhereOrNull((s) => s.source == kind);

  List<AnimeSourceKind> getSourcesWith<T>() {
    final result = <AnimeSourceKind>[];

    for (final source in sources) {
      if (source is T) {
        result.add(source.source);
      }
    }
    return result;
  }

  List<AnimeSourceKind> getTrendingSources() =>
      getSourcesWith<TrendingAnimeContract>();

  List<AnimeSourceKind> getOngoingSources() =>
      getSourcesWith<OngoingAnimeContract>();

  List<AnimeSourceKind> getComlpeteSources() =>
      getSourcesWith<CompleteAnimeContract>();

  List<AnimeSourceKind> getDetailSources() =>
      getSourcesWith<AnimeDetailContract>();

  Future<AnimeDetailModel> detail(AnimeSourceKind kind, String id) async {
    final provider = getSource(kind);

    if (provider is AnimeDetailContract) {
      return (provider as AnimeDetailContract).detail(id);
    }

    throw UnsupportedError('Source does not support detail anime');
  }

  Future<Pagination<AnimeSummaryModel>> trending(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is TrendingAnimeContract) {
      return (provider as TrendingAnimeContract).trending(page: page);
    }
    throw UnsupportedError('Source does not support trending anime');
  }

  Future<Pagination<AnimeSummaryModel>> ongoing(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is OngoingAnimeContract) {
      return (provider as OngoingAnimeContract).ongoing(page: page);
    }
    throw UnsupportedError('Source does not support ongoing anime');
  }

  Future<Pagination<AnimeSummaryModel>> complete(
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
