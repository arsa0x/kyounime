import 'package:dio/dio.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';
import 'package:kyounime/core/utils/pagination.dart';

class OtakudesuSource
    implements
        AnimeContract,
        OngoingAnimeContract,
        CompleteAnimeContract,
        AnimeSearchContract,
        AnimeDetailContract {
  final Dio client;

  const OtakudesuSource(this.client);

  @override
  AnimeSourceKind get source => AnimeSourceKind.otakudesu;

  @override
  Future<Pagination<AnimeSummary>> search(String query, {int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimeDetail> detail(String id) {
    throw UnimplementedError();
  }

  @override
  Future<Pagination<AnimeSummary>> complete({int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<Pagination<AnimeSummary>> ongoing({int page = 1}) {
    throw UnimplementedError();
  }
}
