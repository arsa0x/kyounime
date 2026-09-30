import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/content/domain/contracts/anime_contract.dart';
import 'package:kyounime/content/domain/models/anime_model.dart';
import 'package:kyounime/content/domain/models/pagination.dart';
import 'package:kyounime/content/domain/models/source_kind.dart';
import 'package:kyounime/content/sources/alqanime_source.dart';
import 'package:kyounime/content/sources/animein_source.dart';
import 'package:kyounime/content/sources/mynimeku_source.dart';
import 'package:kyounime/content/sources/nekopoi_source.dart';
import 'package:kyounime/content/sources/otakudesu_source.dart';
import 'package:kyounime/repository/anime_repository.dart';

final animeRepositoryProvider = Provider<AnimeRepository>((ref) {
  final Dio client = Dio();

  final List<AnimeContract> sources = [
    OtakudesuSource(baseUrl: "https://otakudesu.blog", client: client),
    AlqanimeSource(baseUrl: "https://alqanime.net", client: client),
    AnimeinSource(baseUrl: "https://animeinweb.com", client: client),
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
