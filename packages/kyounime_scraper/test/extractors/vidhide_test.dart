import 'package:dio/dio.dart';
import 'package:kyounime_scraper/extractors/vidhide_extractor.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:test/expect.dart';

void main() async {
  final VidhideExtractor vidhideExtractor = VidhideExtractor(client: Dio());

  final result = await vidhideExtractor.extractStream(
    VideoSourceModel(url: "https://odvidhide.com/embed/uuflfz79rpjl"),
  );

  expect(
    result.url,
    "https://odvidhide.com/stream/VncF1686MP1cYBrYEQb-EQ/hjkrhuihghfvu/1792068864/43357200/master.m3u8",
  );
}
