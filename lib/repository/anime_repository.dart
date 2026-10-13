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
      getSourcesWith<AnimeTrendingContract>();

  List<AnimeSourceKind> getOngoingSources() =>
      getSourcesWith<AnimeOngoingContract>();

  List<AnimeSourceKind> getComlpeteSources() =>
      getSourcesWith<AnimeCompletedContract>();

  List<AnimeSourceKind> getDetailSources() =>
      getSourcesWith<AnimeDetailContract>();

  List<AnimeSourceKind> getSearchSources() =>
      getSourcesWith<AnimeSearchContract>();

  Future<Pagination<AnimeSummaryModel>> search(
    AnimeSourceKind kind,
    String query, {
    int page = 1,
  }) async {
    final provider = getSource(kind);

    if (provider is AnimeSearchContract) {
      return (provider as AnimeSearchContract).search(query, page: page);
    }

    throw UnsupportedError('Source does not support search anime');
  }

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
    if (provider is AnimeTrendingContract) {
      return (provider as AnimeTrendingContract).trending(page: page);
    }
    throw UnsupportedError('Source does not support trending anime');
  }

  Future<Pagination<AnimeSummaryModel>> ongoing(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is AnimeOngoingContract) {
      return (provider as AnimeOngoingContract).ongoing(page: page);
    }
    throw UnsupportedError('Source does not support ongoing anime');
  }

  Future<Pagination<AnimeSummaryModel>> complete(
    AnimeSourceKind kind, {
    int page = 1,
  }) async {
    final provider = getSource(kind);
    if (provider is AnimeCompletedContract) {
      return (provider as AnimeCompletedContract).complete(page: page);
    }
    throw UnsupportedError('Source does not support complete anime');
  }

  Future<AnimeStreamModel> getStreamSources({
    required String episodeId,
    required AnimeSourceKind kind,
  }) async {
    final provider = getSource(kind);

    if (provider is AnimeStreamContract) {
      return (provider as AnimeStreamContract).getStreamSources(episodeId);
    }

    throw UnsupportedError('Source does not support stream anime');
  }

  Future<ResolvedAnimeStreamModel> resolveStream({
    required AnimeVideoSourceModel streamSource,
    required AnimeSourceKind kind,
  }) async {
    final provider = getSource(kind);

    if (provider is AnimeStreamContract) {
      return (provider as AnimeStreamContract).resolveStream(streamSource);
    }

    throw UnsupportedError('Source does not support stream anime');
  }
}
