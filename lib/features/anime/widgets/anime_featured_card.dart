import 'package:go_router/go_router.dart';
import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

class AnimeFeaturedCard extends StatelessWidget {
  const AnimeFeaturedCard({required this.entry, super.key});

  final AnimeEntry entry;

  @override
  Widget build(BuildContext context) {
    final cover = entry.content.cover;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 218,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cover != null)
              Image.network(
                cover,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const _CoverFallback(),
              )
            else
              const _CoverFallback(),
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
                      const Icon(Icons.auto_awesome, size: 13, color: AppColors.mauve),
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
                      _SourcePill(label: entry.extension.name),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    entry.content.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      onPressed: () => context.pushNamed(
                        'content-details',
                        pathParameters: {
                          'extensionId': entry.extension.id,
                          'contentId': entry.content.id,
                        },
                        queryParameters: {'kind': rust.ContentKind.anime.name},
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 19),
                      label: const Text('View anime'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mauve,
                        foregroundColor: AppColors.crust,
                        visualDensity: VisualDensity.compact,
                      ),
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
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.text,
        ),
      ),
    ),
  );
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: AppColors.surface0,
    child: Center(
      child: Icon(Icons.movie_outlined, size: 42, color: AppColors.overlay1),
    ),
  );
}
