part of '../screen/home_screen.dart';

class Carousel extends StatelessWidget {
  const Carousel({super.key, required this.items});
  final List<AnimeItem> items;

  @override
  Widget build(BuildContext context) {
    final textColor = adaptiveColor(
      context,
      dark: AppColors.darkText,
      light: AppColors.lightText,
    );

    final surfaceColor = adaptiveColor(
      context,
      dark: AppColors.darkSurface,
      light: AppColors.lightSurface,
    );

    final baseColor = adaptiveColor(
      context,
      dark: AppColors.darkBase,
      light: AppColors.lightBase,
    );

    final overlayColor = adaptiveColor(
      context,
      dark: AppColors.darkOverlay,
      light: AppColors.lightOverlay,
    );

    final primaryColor = adaptiveColor(
      context,
      dark: AppColors.darkPrimary,
      light: AppColors.lightPrimary,
    );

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
                    child:
                        // Image(
                        //   fit: BoxFit.cover,
                        //   image: CachedNetworkImageProvider(
                        //     item.poster.replaceAll("//ass", "/ass"),
                        //     headers: {
                        //       "Accept":
                        //           "image/avif,image/webp,image/png,image/svg+xml,image/*;q=0.8,*/*;q=0.5",
                        //       "Accept-Encoding": "gzip, deflate, br, zstd",
                        //       "Accept-Language": "en-US,en;q=0.9",
                        //       "Host": "xyz-api.animein.net",
                        //       "Referer": "https://animeinweb.com/",
                        //       "User-Agent":
                        //           "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
                        //     },
                        //   ),
                        // ),
                        // CachedNetworkImage(
                        //   imageUrl: item.poster,
                        //   placeholder: (context, url) =>
                        //       Center(child: CircularProgressIndicator()),
                        //   errorWidget: (context, url, error) =>
                        //       Icon(LucideIcons.imageOff),
                        //   httpHeaders: {
                        // "Accept":
                        //     "image/avif,image/webp,image/png,image/svg+xml,image/*;q=0.8,*/*;q=0.5",
                        // "Accept-Encoding": "gzip, deflate, br, zstd",
                        // "Accept-Language": "en-US,en;q=0.9",
                        // "Host": "xyz-api.animein.net",
                        // "Referer": "https://animeinweb.com/",
                        // "User-Agent":
                        //     "Mozilla/5.0 (X11; Linux x86_64; rv:151.0) Gecko/20100101 Firefox/151.0",
                        //   },
                        // ),
                        Image.network(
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
                          surfaceColor.withValues(alpha: 0.1),
                          baseColor,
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
                            color: textColor,
                            height: 1.2,
                            shadows: [
                              Shadow(
                                blurRadius: 12,
                                color: surfaceColor.withValues(alpha: 0.3),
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
                            color: textColor.withValues(alpha: 0.9),
                            shadows: [
                              Shadow(
                                blurRadius: 8,
                                color: overlayColor.withValues(alpha: 0.3),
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
                            color: primaryColor,
                            boxShadow: [
                              BoxShadow(
                                blurRadius: 18,
                                spreadRadius: 0,
                                offset: const Offset(0, 6),
                                color: primaryColor.withValues(alpha: 0.35),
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
                                color: overlayColor,
                              ),
                              Text(
                                "Watch Now",
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: overlayColor,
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
