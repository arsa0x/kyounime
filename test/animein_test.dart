// import 'package:cookie_jar/cookie_jar.dart';
// import 'package:dio/dio.dart';
// import 'package:dio_cookie_manager/dio_cookie_manager.dart';
// import 'package:kyounime/core/models/anime.dart';
// import 'package:kyounime/core/utils/pagination.dart';
// import 'package:kyounime/data/sources/animein.dart';

// void main() async {
//   final client = Dio(
//     BaseOptions(
//       baseUrl: "https://animeinweb.com/api/proxy/3/2",
//       headers: {
//         "Referer": "https://animeinweb.com/",
//         "Host": "animeinweb.com",
//         "User-Agent": "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
//         "x-proxy-secret": "animein-secure-proxy-key-123",
//       },
//     ),
//   );
//   client.interceptors.add(CookieManager(CookieJar()));

//   final animein = AnimeinSource(client);

//   print("=================\ntrending anime:");
//   final trending = await animein.trending();
//   trending.items.forEach((e) => print(e.title));

//   print("=================\ndetail anime:");
//   final detail = await animein.detail("6606");
//   print(detail.title);
//   print(detail.year);

//   print("=================\nepisode list:");
//   var episode = detail.episode;
//   printEpisode(episode);

//   while (episode.hasNext) {
//     episode = await episode.next();
//     printEpisode(episode);
//   }
// }

// void printEpisode(Pagination<AnimeEpisodeModel> episode) {
//   print(episode.items.length);
//   print(episode.hasNext);
//   episode.items.forEach((e) => print(e.title));
// }
