part of '../screen/home_screen.dart';

class ContinueWatchingCard extends StatelessWidget {
  const ContinueWatchingCard({
    super.key,
    required this.title,
    required this.episode,
    required this.progress,
    required this.imageUrl,
  });

  final String title;
  final String episode;
  final double progress;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          SizedBox(
            width: 130,
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(imageUrl, fit: BoxFit.cover),
              ),
            ),
          ),

          Expanded(
            child: SizedBox(
              height: 173,
              child: Column(
                spacing: 6,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),

                  Text(
                    episode,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.darkSubtle,
                    ),
                  ),

                  const Spacer(),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.darkSurface,
                    ),
                  ),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          "${(progress * 100).toInt()}% watched",
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.darkSubtle,
                          ),
                        ),
                      ),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: AppColors.darkPrimary,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Icon(
                              LucideIcons.play,
                              size: 16,
                              color: AppColors.darkOverlay,
                            ),
                            Text(
                              "Continue",
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkOverlay,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
