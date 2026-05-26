part of 'widgets.dart';

class Carousel extends StatelessWidget {
  const Carousel({super.key, required this.items});
  final List<AnimeItem> items;

  @override
  Widget build(BuildContext context) {
    return CarouselSlider(
      options: CarouselOptions(
        height: 420,
        autoPlay: true,
        viewportFraction: 1,
        enlargeCenterPage: false,
        enableInfiniteScroll: false,
        autoPlayAnimationDuration: const Duration(milliseconds: 1000),
        onPageChanged: (index, _) {
          context.read<CarouselCubit>().setIndex(index);
        },
      ),

      items: items
          .map(
            (item) => Stack(
              fit: StackFit.expand,
              children: [
                SizedBox.expand(
                  child: Image.network(item.poster, fit: BoxFit.cover),
                ),

                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0x66000000),
                        AppColors.darkBase,
                      ],
                      stops: [0.2, 0.5, 1],
                    ),
                  ),
                ),

                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 28,
                  child: Column(
                    spacing: 10,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          shadows: [
                            Shadow(
                              blurRadius: 12,
                              color: AppColors.darkSurface,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),

                      Text(
                        item.genre.join(", "),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.9),
                          shadows: const [
                            Shadow(blurRadius: 8, color: Colors.black54),
                          ],
                        ),
                      ),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(100),
                          color: AppColors.darkPrimary,
                          boxShadow: [
                            BoxShadow(
                              blurRadius: 18,
                              spreadRadius: 0,
                              offset: const Offset(0, 6),
                              color: AppColors.darkPrimary.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ],
                        ),
                        child: Row(
                          spacing: 8,
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(
                              LucideIcons.play,
                              size: 18,
                              color: AppColors.darkOverlay,
                            ),
                            Text(
                              "Watch Now",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkOverlay,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
          .toList(),
    );
  }
}
