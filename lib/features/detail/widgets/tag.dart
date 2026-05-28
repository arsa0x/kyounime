part of '../screen/detail_screen.dart';

class Tag extends StatelessWidget {
  const Tag({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final overlayColor = adaptiveColor(
      context,
      dark: AppColors.darkOverlay,
      light: AppColors.lightOverlay,
    );

    final subtleColor = adaptiveColor(
      context,
      dark: AppColors.darkSubtle,
      light: AppColors.lightSubtle,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: overlayColor,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: subtleColor,
        ),
      ),
    );
  }
}
