part of '../screen/home_screen.dart';

class CarouselIndicator extends StatelessWidget {
  const CarouselIndicator({super.key, required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CarouselCubit, int>(
      builder: (context, state) {
        return Row(
          spacing: 6,
          children: List.generate(
            count,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              width: state == index ? 12 : 6,
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                color: state == index
                    ? adaptiveColor(
                        context,
                        dark: AppColors.darkPrimary,
                        light: AppColors.lightPrimary,
                      )
                    : adaptiveColor(
                        context,
                        dark: AppColors.darkMuted,
                        light: AppColors.lightMuted,
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}
