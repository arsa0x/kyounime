import 'dart:ui' as ui;

import 'package:kyounime/features/extensions/shared/extension_image.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

class ContentFeaturedCard extends StatelessWidget {
  const ContentFeaturedCard({
    required this.content,
    required this.sourceName,
    required this.extensionId,
    required this.contentKind,
    super.key,
  });

  final rust.ContentSummary content;
  final String sourceName;
  final String extensionId;
  final rust.ContentKind contentKind;

  @override
  Widget build(BuildContext context) {
    final banner = content.banner;
    final poster = content.poster;
    final fallbackIcon = contentKind == rust.ContentKind.manga
        ? Icons.menu_book_outlined
        : Icons.movie_outlined;

    Widget posterBackdrop() => ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: Transform.scale(
        scale: 1.18,
        child: ExtensionImage(
          extensionId: extensionId,
          url: poster!,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _CoverFallback(icon: fallbackIcon),
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 218,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (banner != null)
              ExtensionImage(
                extensionId: extensionId,
                url: banner,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => poster == null
                    ? _CoverFallback(icon: fallbackIcon)
                    : posterBackdrop(),
              )
            else if (poster != null)
              posterBackdrop()
            else
              _CoverFallback(icon: fallbackIcon),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x16000000),
                    Color(0x35000000),
                    Color(0xE811111B),
                  ],
                  stops: [0, 0.42, 1],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 13,
                        color: AppColors.mauve,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'FEATURED',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.mauve,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const Spacer(),
                      _SourcePill(label: sourceName),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    content.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      height: 1.08,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourcePill extends StatelessWidget {
  const _SourcePill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.crust.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.text),
      ),
    ),
  );
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface0,
    child: Center(child: Icon(icon, size: 42, color: AppColors.overlay1)),
  );
}
