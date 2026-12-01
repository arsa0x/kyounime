import 'package:go_router/go_router.dart';
import 'package:kyounime/features/extensions/shared/extension_image.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

class ContentTile extends StatelessWidget {
  const ContentTile({
    required this.content,
    required this.extensionId,
    required this.extensionName,
    required this.contentKind,
    super.key,
  });

  final rust.ContentSummary content;
  final String extensionId;
  final String extensionName;
  final rust.ContentKind contentKind;

  @override
  Widget build(BuildContext context) {
    final poster = content.poster;
    final fallbackIcon = contentKind == rust.ContentKind.manga
        ? Icons.menu_book_outlined
        : Icons.movie_outlined;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => context.pushNamed(
          'content-details',
          pathParameters: {'extensionId': extensionId, 'contentId': content.id},
          queryParameters: {'kind': contentKind.name},
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 88,
                  height: 120,
                  child: poster == null
                      ? _CoverFallback(icon: fallbackIcon)
                      : ExtensionImage(
                          extensionId: extensionId,
                          url: poster,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _CoverFallback(icon: fallbackIcon),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      content.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      extensionName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: AppColors.subtext0),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      contentKind.name[0].toUpperCase() +
                          contentKind.name.substring(1),
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.overlay1),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.overlay1,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface0,
    child: Center(child: Icon(icon, color: AppColors.overlay1, size: 24)),
  );
}
