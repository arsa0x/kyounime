import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';
import 'package:kyounime/data/repository/anime_repository.dart';
import 'package:kyounime/data/sources/alqanime.dart';
import 'package:kyounime/data/sources/mynimeku.dart';
import 'package:kyounime/data/sources/nekopoi.dart';
import 'package:kyounime/data/sources/otakudesu.dart';

final animeRepositoryProvider = Provider<AnimeRepository>((ref) {
  final Dio animeinClient = Dio(BaseOptions(baseUrl: "https://animeinweb.com"));
  animeinClient.interceptors.add(CookieManager(CookieJar()));

  final List<AnimeContract> sources = [
    OtakudesuSource(Dio(BaseOptions(baseUrl: "https://otakudesu.blog"))),
    // AnimeinSource(animeinClient),
    AlqanimeSource(Dio(BaseOptions(baseUrl: "https://alqanime.net"))),
    MynimekuSource(Dio(BaseOptions(baseUrl: "https://www.mynimeku.com"))),
    NekopoiSource(Dio(BaseOptions(baseUrl: "https://nekopoi.care"))),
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

final trendingAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummary>, AnimeFetchParam>((
      ref,
      param,
    ) async {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.trending(param.kind, page: param.page);
    });

final ongoingAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummary>, AnimeFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.ongoing(param.kind, page: param.page);
    });

final completeAnimeProvider =
    FutureProvider.family<Pagination<AnimeSummary>, AnimeFetchParam>((
      ref,
      param,
    ) {
      final repository = ref.watch(animeRepositoryProvider);
      return repository.complete(param.kind, page: param.page);
    });
