import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:kyounime/data/sources/animein.dart';

void main() async {
  final client = Dio(
    BaseOptions(
      baseUrl: "https://animeinweb.com/api/proxy/3/2",
      headers: {
        "Referer": "https://animeinweb.com/",
        "Host": "animeinweb.com",
        "User-Agent": "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
        "x-proxy-secret": "animein-secure-proxy-key-123",
      },
    ),
  );
  client.interceptors.add(CookieManager(CookieJar()));

  final animein = AnimeinSource(client);
  final trending = await animein.trending();

  trending.items.forEach((e) => print(e.title));
}
