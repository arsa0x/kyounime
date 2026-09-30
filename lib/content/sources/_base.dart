import 'package:dio/dio.dart';
import 'package:kyounime/content/domain/contracts/anime_contract.dart';

abstract class AnimeSourceBase implements AnimeContract {
  final Dio client;
  final String baseUrl;
  final Options? requestOptions;

  const AnimeSourceBase({
    required this.client,
    required this.baseUrl,
    this.requestOptions,
  });

  Future<Response<T>> get<T>(
    String path, {
    Options? options,
    CancelToken? cancelToken,
    Map<String, dynamic>? queryParameters,
  }) {
    return client.get<T>(
      "$baseUrl$path",
      options: options ?? requestOptions,
      cancelToken: cancelToken,
      queryParameters: queryParameters,
    );
  }
}
