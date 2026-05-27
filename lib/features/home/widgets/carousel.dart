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
            (item) => GestureDetector(
              onTap: () {
                context.push("/detail/${item.id}", extra: item);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SizedBox.expand(
                    child: Image.network(
                      item.poster,
                      fit: BoxFit.cover,
                      headers: {
                        "Accept":
                            "image/avif,image/webp,image/png,image/svg+xml,image/*;q=0.8,*/*;q=0.5",
                        "Accept-Encoding": "gzip, deflate, br, zstd",
                        "Accept-Language": "en-US,en;q=0.9",
                        "Host": "xyz-api.animein.net",
                        "Referer": "https://animeinweb.com/",
                        "User-Agent":
                            "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
                      },
                    ),
                  ),

                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Color(0x66000000),
                          adaptiveColor(
                            context,
                            dark: AppColors.darkBase,
                            light: AppColors.lightBase,
                          ),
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
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkText,
                            height: 1.2,
                            shadows: [
                              Shadow(
                                blurRadius: 12,
                                color: AppColors.darkSurface.withValues(
                                  alpha: 0.3,
                                ),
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
                            color: AppColors.darkText.withValues(alpha: 0.9),
                            shadows: [
                              Shadow(
                                blurRadius: 8,
                                color: AppColors.darkOverlay.withValues(
                                  alpha: 0.3,
                                ),
                              ),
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
                            color: adaptiveColor(
                              context,
                              dark: AppColors.darkPrimary,
                              light: AppColors.lightPrimary,
                            ),
                            boxShadow: [
                              BoxShadow(
                                blurRadius: 18,
                                spreadRadius: 0,
                                offset: const Offset(0, 6),
                                color: adaptiveColor(
                                  context,
                                  dark: AppColors.darkPrimary,
                                  light: AppColors.lightPrimary,
                                ).withValues(alpha: 0.35),
                              ),
                            ],
                          ),
                          child: Row(
                            spacing: 8,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.play,
                                size: 18,
                                color: adaptiveColor(
                                  context,
                                  dark: AppColors.darkOverlay,
                                  light: AppColors.lightOverlay,
                                ),
                              ),
                              Text(
                                "Watch Now",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: adaptiveColor(
                                    context,
                                    dark: AppColors.darkOverlay,
                                    light: AppColors.lightOverlay,
                                  ),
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
            ),
          )
          .toList(),
    );
  }
}
