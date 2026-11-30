import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:material_ui/material_ui.dart';

/// Loads an image using the headers declared by its owning extension.
///
/// The URL is still fetched and decoded by Flutter. Rust only resolves the
/// extension's manifest rules for this particular URL.
class ExtensionImage extends StatelessWidget {
  const ExtensionImage({
    required this.extensionId,
    required this.url,
    this.width,
    this.height,
    this.fit,
    this.errorBuilder,
    super.key,
  });

  final String extensionId;
  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  @override
  Widget build(BuildContext context) {
    Map<String, String>? headers;

    try {
      final resolved = ExtensionService.instance.resolveImageHeaders(
        extensionId: extensionId,
        imageUrl: url,
      );
      if (resolved.isNotEmpty) headers = resolved;
    } catch (_) {
      // Preserve the normal network-image fallback if the extension service
      // is unavailable or the URL does not need custom headers.
    }

    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      headers: headers,
      errorBuilder: errorBuilder,
    );
  }
}
