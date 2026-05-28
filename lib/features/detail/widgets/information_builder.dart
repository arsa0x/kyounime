part of '../screen/detail_screen.dart';

class InformationBuilder extends StatelessWidget {
  const InformationBuilder({super.key, required this.anime});

  final Anime anime;

  @override
  Widget build(BuildContext context) {
    final surfaceColor = adaptiveColor(
      context,
      dark: AppColors.darkSurface,
      light: AppColors.lightSurface,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          _InfoTile(title: "Title", value: anime.title),
          _InfoTile(title: "Studio", value: anime.studio ?? ""),
          _InfoTile(
            title: "Status",
            value: AnimeStatus.toStatusString(
              anime.status ?? AnimeStatus.unknown,
            ),
          ),
          // _InfoTile(title: "Episodes", value:anime.),
          //
          _InfoTile(
            title: "Release",
            value: anime.releaseDate?.toString() ?? "-",
          ),
          _InfoTile(
            title: "Day",
            value: anime.day?.toString().capitalize() ?? "-",
          ),
          _InfoTile(title: "Studio", value: anime.studio ?? "-"),
          _InfoTile(
            title: "Type",
            value: AnimeType.toTypeString(anime.animeType ?? AnimeType.unknown),
          ),
          _InfoTile(title: "Genre", value: anime.genres.join(", ")),
          _InfoTile(title: "Rating", value: anime.score?.toString() ?? "-"),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.title, required this.value});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: subtleColor, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              softWrap: true,
              style: TextStyle(color: textColor, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
