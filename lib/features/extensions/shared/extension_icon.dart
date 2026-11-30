import 'dart:io';

import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Displays an extension's packaged icon, with a remote catalog fallback and
/// a generic placeholder when no usable asset is available.
class ExtensionIcon extends StatefulWidget {
  const ExtensionIcon({
    super.key,
    required this.extensionId,
    this.remoteUrl,
    this.size = 48,
  });

  final String extensionId;
  final String? remoteUrl;
  final double size;

  @override
  State<ExtensionIcon> createState() => _ExtensionIconState();
}

class _ExtensionIconState extends State<ExtensionIcon> {
  late Future<File?> _asset;

  @override
  void initState() {
    super.initState();
    _loadAsset();
  }

  @override
  void didUpdateWidget(covariant ExtensionIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.extensionId != widget.extensionId) {
      _loadAsset();
    }
  }

  void _loadAsset() {
    _asset = ExtensionService.instance.extensionAssetFile(
      extensionId: widget.extensionId,
      kind: 'icon',
    );
  }

  Widget _fallback(BuildContext context) {
    return Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      color: AppColors.surface0,
      child: const Icon(
        Icons.extension_rounded,
        color: AppColors.mauve,
        size: 25,
      ),
    );
  }

  Widget _networkFallback(BuildContext context) {
    final uri = Uri.tryParse(widget.remoteUrl ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return _fallback(context);
    }

    return Image.network(
      uri.toString(),
      width: widget.size,
      height: widget.size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _fallback(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: widget.size,
        child: FutureBuilder<File?>(
          future: _asset,
          builder: (context, snapshot) {
            final file = snapshot.data;
            if (file == null) return _networkFallback(context);

            return Image.file(
              file,
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  _networkFallback(context),
            );
          },
        ),
      ),
    );
  }
}
