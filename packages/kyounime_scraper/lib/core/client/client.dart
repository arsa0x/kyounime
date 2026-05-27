import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';

class Client {
  final BaseOptions options;
  late Dio dio;

  Client({BaseOptions? options}) : options = options ?? BaseOptions();

  Dio createDio({
    String? baseUrl,
    Map<String, dynamic>? headers,
    bool useCookie = false,
  }) {
    dio = Dio(
      options.copyWith(
        baseUrl: baseUrl,
        headers: {...options.headers, ...?headers},
      ),
    );

    if (useCookie) {
      dio.interceptors.add(CookieManager(CookieJar()));
    }

    return dio;
  }
}
