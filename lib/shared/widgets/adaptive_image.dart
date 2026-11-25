import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

sealed class ImageSource {
  const ImageSource();
}

class NetworkSource extends ImageSource {
  final String url;
  final Map<String, String>? headers;
  final Widget Function(BuildContext, Widget, ImageChunkEvent?)? loadingBuilder;

  const NetworkSource(this.url, {this.headers, this.loadingBuilder});
}

class BytesSource extends ImageSource {
  final Uint8List bytes;
  const BytesSource(this.bytes);
}

class PathSource extends ImageSource {
  final String path;
  const PathSource(this.path);
}

class AdaptiveImage extends StatelessWidget {
  const AdaptiveImage({
    super.key,
    required this.source,
    this.width,
    this.height,
    this.fit,
    this.errorBuilder,
    this.alignment = AlignmentGeometry.center,
  });
  final ImageSource source;

  final double? width;
  final double? height;
  final BoxFit? fit;
  final AlignmentGeometry alignment;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return switch (source) {
      NetworkSource(
        url: var url,
        headers: var headers,
        loadingBuilder: var loadingBuilder,
      ) =>
        Image.network(
          url,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          errorBuilder:
              errorBuilder ??
              (_, _, _) =>
                  _buildImageError(colors, width: width, height: height),
          loadingBuilder:
              loadingBuilder ??
              (_, child, progress) {
                if (progress == null) {
                  return child;
                }
                return _buildImageLoading(colors, width: width, height: height);
              },
          headers: headers,
        ),
      BytesSource(bytes: var bytes) => Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        errorBuilder:
            errorBuilder ??
            (_, _, _) => _buildImageError(colors, width: width, height: height),
      ),
      PathSource(path: var path) => Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        errorBuilder:
            errorBuilder ??
            (_, _, _) => _buildImageError(colors, width: width, height: height),
      ),
    };
  }

  Widget _buildImageLoading(
    ColorScheme colors, {
    double? width,
    double? height,
  }) {
    return Container(
      color: colors.surfaceContainer,
      width: width,
      height: height,
      child: Center(child: CircularProgressIndicator(color: colors.secondary)),
    );
  }

  Widget _buildImageError(ColorScheme colors, {double? width, double? height}) {
    return Container(
      color: colors.surfaceContainer,
      width: width,
      height: height,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: colors.onSurfaceVariant,
          size: 32,
        ),
      ),
    );
  }
}
