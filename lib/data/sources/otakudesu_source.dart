import 'package:dio/dio.dart';
import 'package:kyounime/core/contracts/anime_contract.dart';
import 'package:kyounime/core/models/anime.dart';
import 'package:kyounime/core/models/source_kind.dart';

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
  Future<AnimePage> search(String query, {int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimeDetail> detail(AnimeSummary item) {
    throw UnimplementedError();
  }

  @override
  Future<AnimePage> complete({int page = 1}) {
    throw UnimplementedError();
  }

  @override
  Future<AnimePage> ongoing({int page = 1}) {
    throw UnimplementedError();
  }
}
