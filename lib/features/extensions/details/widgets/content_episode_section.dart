import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../content_details_controller.dart';
import 'content_details_widgets.dart';
import 'content_media_section.dart';

class ContentEpisodeSection extends StatelessWidget {
  const ContentEpisodeSection({
    super.key,
    required this.extensionId,
    required this.controller,
    required this.episodes,
    required this.isManga,
    required this.onSelect,
  });

  final String extensionId;
  final ContentDetailsController controller;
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
            controller: controller,
            onSelect: onSelect,
          ),
      SignalBuilder(
        builder: (context) {
          if (controller.selectedEpisode.value == null) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.only(top: 20),
            child: ContentMediaSection(
              extensionId: extensionId,
              controller: controller,
              isManga: isManga,
            ),
          );
        },
      ),
    ],
  );
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({
    required this.episode,
    required this.index,
    required this.isManga,
    required this.controller,
    required this.onSelect,
  });

  final rust.Episode episode;
  final int index;
  final bool isManga;
  final ContentDetailsController controller;
  final ValueChanged<rust.Episode> onSelect;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      final selected = controller.selectedEpisode.value?.id == episode.id;
      final title =
          episode.title ??
          (episode.number == null
              ? '${isManga ? 'Chapter' : 'Episode'} ${index + 1}'
              : '${isManga ? 'Chapter' : 'Episode'} ${episode.number}');
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Material(
          color: selected ? AppColors.surface0 : AppColors.mantle,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(episode),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.mauve : AppColors.surface0,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${episode.number ?? index + 1}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected ? AppColors.crust : AppColors.subtext1,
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
                    selected
                        ? Icons.keyboard_arrow_up_rounded
                        : (isManga
                              ? Icons.menu_book_outlined
                              : Icons.play_circle_outline),
                    color: selected ? AppColors.mauve : AppColors.overlay1,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
