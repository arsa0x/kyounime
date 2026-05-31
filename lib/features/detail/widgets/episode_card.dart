part of '../screen/detail_screen.dart';

class EpisodeCard extends StatelessWidget {
  const EpisodeCard({
    super.key,
    required this.title,
    required this.onTap,
    this.number,
  });

  final String title;
  final int? number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaceColor = adaptiveColor(
      context,
      dark: AppColors.darkSurface,
      light: AppColors.lightSurface,
    );

    final textColor = adaptiveColor(
      context,
      dark: AppColors.darkText,
      light: AppColors.lightText,
    );

    final subtleColor = adaptiveColor(
      context,
      dark: AppColors.darkSubtle,
      light: AppColors.lightSubtle,
    );

    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.darkPrimary.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(LucideIcons.play),
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Gap(4),
                    Text(
                      "Tap to watch",
                      style: TextStyle(color: subtleColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
