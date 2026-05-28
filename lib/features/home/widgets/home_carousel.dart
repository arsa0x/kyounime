part of '../screen/home_screen.dart';

class HomeCarousel extends StatelessWidget {
  const HomeCarousel({super.key, required this.items});

  final List<AnimeItem> items;

  static Widget skeleton() {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        SizedBox(
          height: 420,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Skeleton(height: 420, width: double.infinity, radius: 0),

              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x33000000),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Skeleton(height: 24, width: double.infinity),

                    const SizedBox(height: 8),

                    Skeleton(
                      height: 24,
                      width:
                          MediaQueryData.fromView(
                            WidgetsBinding
                                .instance
                                .platformDispatcher
                                .views
                                .first,
                          ).size.width *
                          0.6,
                    ),

                    const SizedBox(height: 14),

                    Row(
                      spacing: 8,
                      children: const [
                        Skeleton(height: 12, width: 50, radius: 100),
                        Skeleton(height: 4, width: 4, radius: 100),
                        Skeleton(height: 12, width: 60, radius: 100),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 6,
          child: Row(
            children: List.generate(
              6,
              (index) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(100),
                  color: AppColors.darkOverlay,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Carousel(items: items),
        Positioned(bottom: 6, child: CarouselIndicator(count: items.length)),
      ],
    );
  }
}
