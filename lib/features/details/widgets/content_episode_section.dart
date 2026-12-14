import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

import 'content_details_widgets.dart';

class ContentEpisodeSection extends StatelessWidget {
  const ContentEpisodeSection({
    super.key,
    required this.episodes,
    required this.isManga,
    required this.onSelect,
  });

  final List<rust.Episode> episodes;
  final bool isManga;
  final ValueChanged<rust.Episode> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(
            isManga ? 'Chapters' : 'Episodes',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Spacer(),
          Text(
            '${episodes.length} available',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: AppColors.overlay1),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (episodes.isEmpty)
        const DetailsEmptyPanel(
          message: 'This source has not provided any entries yet.',
        )
      else
        for (var index = 0; index < episodes.length; index++)
          _EpisodeTile(
            episode: episodes[index],
            index: index,
            isManga: isManga,
            onTap: () => onSelect(episodes[index]),
          ),
    ],
  );
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.episode,
    required this.index,
    required this.isManga,
    required this.onTap,
  });

  final rust.Episode episode;
  final int index;
  final bool isManga;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title =
        episode.title ??
        (episode.number == null
            ? '${isManga ? 'Chapter' : 'Episode'} ${index + 1}'
            : '${isManga ? 'Chapter' : 'Episode'} ${episode.number}');
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.surface0,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${episode.number ?? index + 1}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.subtext1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (episode.date != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          episode.date!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(
                  isManga
                      ? Icons.menu_book_outlined
                      : Icons.play_circle_outline,
                  color: AppColors.overlay1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
