import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class ExtensionExploreCard extends StatelessWidget {
  const ExtensionExploreCard({
    super.key,
    required this.onExplore,
    required this.onInstall,
  });

  final VoidCallback onExplore;
  final VoidCallback onInstall;

  static const _artworkUrl =
      'https://cdn.pixabay.com/photo/2023/07/31/13/42/female-portrait-8161030_1280.png';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF382B58), Color(0xFF28213F), Color(0xFF181825)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 190,
            child: Image.network(
              _artworkUrl,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.expand(),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    stops: const [0.0, 0.42, 1.0],
                    colors: [
                      const Color(0xFF28213F),
                      const Color(0xFF28213F).withValues(alpha: 0.94),
                      const Color(0xFF181825).withValues(alpha: 0.12),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mauve.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'THE WORLD OF ANIME & MANGA',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.pink,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w800,
                      fontSize: 9,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 235),
                  child: Text(
                    'Find your next\nworld to explore.',
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      height: 1.08,
                      letterSpacing: -0.6,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(
                    'Bring your favorite anime and manga sources together.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.subtext0,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: onExplore,
                      icon: const Icon(Icons.explore_rounded, size: 18),
                      label: const Text('Explore sources'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mauve,
                        foregroundColor: AppColors.crust,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Install from ZIP',
                      onPressed: onInstall,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.text.withValues(alpha: 0.10),
                        foregroundColor: AppColors.text,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.file_upload_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
