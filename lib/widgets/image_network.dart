import 'package:flutter/material.dart';
import 'package:kyounime/domain/models/source_kind.dart';

class ImageNetwork extends StatelessWidget {
  const ImageNetwork(this.url, {super.key, required this.source, this.fit});
  final String url;
  final AnimeSourceKind source;
  final BoxFit? fit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Image.network(
      url,
      fit: fit ?? BoxFit.cover,
      headers: switch (source) {
        AnimeSourceKind.animein => {
          "Accept":
              "image/avif,image/webp,image/png,image/svg+xml,"
              "image/*;q=0.8,*/*;q=0.5",
          "Accept-Language": "en-US,en;q=0.9",
          "Host": "xyz-api.animein.net",
          "Referer": "https://animeinweb.com/",
          "User-Agent":
              "Mozilla/5.0 (X11; Linux x86_64; rv:153.0) "
              "Gecko/20100101 Firefox/153.0",
        },
        _ => {},
      },
      errorBuilder: (_, _, _) {
        return _buildImageError(colors);
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }

        return _buildImageLoading(colors);
      },
    );
  }

  Widget _buildImageError(ColorScheme colors) {
    return Container(
      color: colors.surfaceContainer,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: colors.onSurfaceVariant,
          size: 32,
        ),
      ),
    );
  }

  Widget _buildImageLoading(ColorScheme colors) {
    return Container(
      color: colors.surfaceContainer,
      child: Center(child: CircularProgressIndicator(color: colors.secondary)),
    );
  }
}

// class ImageRequest {
//   final String url;
//   final AnimeSourceKind source;
//
//   const ImageRequest({required this.url, required this.source});
//
//   @override
//   bool operator ==(Object other) {
//     return other is ImageRequest && other.url == url && other.source == source;
//   }
//
//   @override
//   int get hashCode => Object.hash(url, source);
// }
//
// class ImageLoader {
//   final Dio client;
//
//   const ImageLoader({required this.client});
//
//   Future<Uint8List> load(ImageRequest request) async {
//     client.httpClientAdapter = IOHttpClientAdapter();
//     final response = await switch (request.source) {
//       AnimeSourceKind.animein => client.get<List<int>>(
//         request.url,
//         options: Options(
//           responseType: ResponseType.bytes,
//           headers: {
//             "Accept": "image/avif,image/webp,image/png,image/svg+xml,image/*;q=0.8,*/*;q=0.5",
//             "Accept-Language": "en-US,en;q=0.9",
//             "Host": "xyz-api.animein.net",
//             "Referer": "https://animeinweb.com/",
//             "User-Agent": "Mozilla/5.0 (X11; Linux x86_64; rv:153.0) Gecko/20100101 Firefox/153.0",
//           },
//         ),
//       ),
//       _ => client.get<List<int>>(
//         request.url,
//         options: Options(responseType: ResponseType.bytes),
//       ),
//     };
//
//     final data = response.data;
//
//     if (data == null) {
//       throw StateError('Image response is empty: ${request.url}');
//     }
//
//     return Uint8List.fromList(data);
//   }
// }
