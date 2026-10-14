import 'package:dio/dio.dart';
import 'package:kyounime_scraper/sources/otakudesu_source.dart';

void main() async {
  final OtakudesuSource otakudesuSource = OtakudesuSource(
    baseUrl: "https://otakudesu.blog",
    client: Dio(),
  );

  final ongoing = await otakudesuSource.ongoing(page: 0);
  print("title: ${ongoing.items[2].title}");

  final detail = await otakudesuSource.detail(ongoing.items[2].id);
  print("episode: ${detail.episode.items.length}");

  final eps = await otakudesuSource.getStreamSources(
    detail.episode.items[0].id,
  );

  for (final e in eps.sources) {
    print("url: ${e.url} (${e.quality}) [${e.server}]");
  }

  final st = await otakudesuSource.resolveStream(
    streamSource: eps.sources[0],
    extra: detail.episode.items[0].id,
  );
  print("resolved: ${st.url}");
}
