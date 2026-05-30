part of "../screen/more_screen.dart";

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: adaptiveColor(
          context,
          light: AppColors.lightSubtle,
          dark: AppColors.darkSubtle,
        ),
      ),
    );
  }
}
