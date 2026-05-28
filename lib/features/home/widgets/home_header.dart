part of '../screen/home_screen.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text.rich(
            TextSpan(
              text: 'Kyou',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: adaptiveColor(
                  context,
                  dark: AppColors.darkPrimary,
                  light: AppColors.darkPrimary,
                ),
              ),
              children: [
                TextSpan(
                  text: 'nime',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: adaptiveColor(
                      context,
                      dark: AppColors.darkText,
                      light: AppColors.darkText,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Icon(
            LucideIcons.search,
            color: adaptiveColor(
              context,
              dark: AppColors.darkText,
              light: AppColors.darkText,
            ),
          ),
        ],
      ),
    );
  }
}
