import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/data/sources/animein_source.dart';
import 'package:kyounime/domain/contracts/anime_contract.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/domain/models/pagination.dart';
import 'package:kyounime/domain/models/source_kind.dart';
import 'package:kyounime/data/sources/alqanime_source.dart';
import 'package:kyounime/data/sources/mynimeku_source.dart';
import 'package:kyounime/data/sources/nekopoi_source.dart';
import 'package:kyounime/data/sources/otakudesu_source.dart';
import 'package:kyounime/providers/client_provider.dart';
import 'package:kyounime/repository/anime_repository.dart';

final animeRepositoryProvider = Provider<AnimeRepository>((ref) {
  final client = ref.watch(clientProvider);
  final clientWithCookie = ref.watch(clientWithCookieProvider);

  final List<AnimeContract> sources = [
    OtakudesuSource(baseUrl: "https://otakudesu.blog", client: client),
    AlqanimeSource(baseUrl: "https://alqanime.net", client: client),
    AnimeinSource(
      baseUrl: "https://animeinweb.com/api/proxy/3/2",
      client: clientWithCookie,
      requestOptions: Options(
        headers: {
          "Referer": "https://animeinweb.com",
          "Host": "animeinweb.com",
          "User-Agent": "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
          "x-proxy-secret": "animein-secure-proxy-key-123",
        },
      ),
    ),
    MynimekuSource(baseUrl: "https://www.mynimeku.com", client: client),
    NekopoiSource(baseUrl: "https://nekopoi.care", client: client),
  ];

  return AnimeRepository(sources);
});

class AnimeFetchParam {
  final int page;
  final AnimeSourceKind kind;

  const AnimeFetchParam({required this.kind, this.page = 1});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimeFetchParam &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          page == other.page;

  @override
  int get hashCode => kind.hashCode ^ page.hashCode;
}

class AnimeDetailFetchParam {
  final String id;
  final AnimeSourceKind kind;

  const AnimeDetailFetchParam({required this.kind, required this.id});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimeDetailFetchParam &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          id == other.id;

  @override
  int get hashCode => kind.hashCode ^ id.hashCode;
}

class AnimeSearchParam {
  final String query;
  final AnimeSourceKind kind;
  final int page;

  const AnimeSearchParam({
    required this.kind,
    required this.query,
    this.page = 1,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimeSearchParam &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          query == other.query &&
          page == other.page;

  @override
  int get hashCode => Object.hash(kind, query);
}

final searchAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummaryModel>, AnimeSearchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.search(param.kind, param.query);
    });

final detailAnimeProvider =
    FutureProvider.family<AnimeDetailModel, AnimeDetailFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.detail(param.kind, param.id);
    });

class AnimeStreamFetchParam {
  final String episodeId;
  final int index;
  final AnimeSourceKind kind;

  const AnimeStreamFetchParam({
    required this.kind,
    required this.episodeId,
    this.index = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AnimeStreamFetchParam &&
          runtimeType == other.runtimeType &&
          kind == other.kind &&
          episodeId == other.episodeId &&
          index == other.index;

  @override
  int get hashCode => kind.hashCode ^ episodeId.hashCode;
}

final getStreamSourcesAnimeProvider =
    FutureProvider.family<AnimeStreamModel, AnimeStreamFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.getStreamSources(
        episodeId: param.episodeId,
        kind: param.kind,
      );
    }, isAutoDispose: true);

class AnimeStreamResolvedFetchParam {
  final AnimeSourceKind kind;
  final AnimeVideoSourceModel streamSource;
  const AnimeStreamResolvedFetchParam({
    required this.kind,
    required this.streamSource,
  });
}

final resolveStreamAnimeProvider =
    FutureProvider.family<
      ResolvedAnimeStreamModel,
      AnimeStreamResolvedFetchParam
    >((ref, param) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.resolveStream(
        kind: param.kind,
        streamSource: param.streamSource,
      );
    }, isAutoDispose: true);

final trendingAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummaryModel>, AnimeFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.trending(param.kind, page: param.page);
    });

final ongoingAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummaryModel>, AnimeFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.ongoing(param.kind, page: param.page);
    });

final completeAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummaryModel>, AnimeFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.complete(param.kind, page: param.page);
    });
