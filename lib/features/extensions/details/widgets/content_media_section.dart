import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/features/extensions/shared/extension_image.dart';
import 'package:kyounime/features/player/player_page.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import '../content_details_controller.dart';
import 'content_details_widgets.dart';

class ContentMediaSection extends StatelessWidget {
  const ContentMediaSection({
    super.key,
    required this.extensionId,
    required this.controller,
    required this.isManga,
  });

  final String extensionId;
  final ContentDetailsController controller;
  final bool isManga;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      if (!controller.supportsMedia) {
        return const DetailsEmptyPanel(
          message: 'This extension does not provide media for entries.',
        );
      }
      if (controller.isLoadingSources.value) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (controller.sourceError.value != null) {
        return DetailsFailurePanel(
          message: controller.sourceError.value.toString(),
          onRetry: () {
            final selected = controller.selectedEpisode.value;
            if (selected != null) unawaited(controller.selectEpisode(selected));
          },
        );
      }

      final sources = controller.mediaSources.value;
      if (sources.isEmpty) {
        return const DetailsEmptyPanel(
          message: 'No media sources were returned for this entry.',
        );
      }

      if (isManga) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chapter pages',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (var index = 0; index < sources.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ExtensionImage(
                    extensionId: extensionId,
                    url: sources[index].url,
                    headers: sources[index].headers,
                    fit: BoxFit.contain,
                    frameBuilder:
                        (context, child, frame, wasSynchronouslyLoaded) {
                          if (wasSynchronouslyLoaded || frame != null) {
                            return child;
                          }

                          return Container(
                            height: 220,
                            color: AppColors.mantle,
                            alignment: Alignment.center,
                            child: const CircularProgressIndicator(),
                          );
                        },
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        height: 220,
                        color: AppColors.mantle,
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(),
                      );
                    },
                    errorBuilder: (_, _, _) => Container(
                      padding: const EdgeInsets.all(16),
                      color: AppColors.mantle,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            color: AppColors.overlay1,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              sources[index].label ??
                                  'Unable to load page ${index + 1}.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Available servers',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          for (final source in sources)
            ContentMediaSourceTile(controller: controller, source: source),
        ],
      );
    },
  );
}

class ContentMediaSourceTile extends StatelessWidget {
  const ContentMediaSourceTile({
    super.key,
    required this.controller,
    required this.source,
  });
  final ContentDetailsController controller;
  final rust.MediaSource source;

  @override
  Widget build(BuildContext context) => SignalBuilder(
    builder: (context) {
      final isResolving = controller.resolvingSource.value == source;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: AppColors.mantle,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: isResolving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.play_circle_outline_rounded,
                    color: AppColors.lavender,
                  ),
            title: Text(source.label ?? 'Streaming server'),
            subtitle: Text(
              Uri.tryParse(source.url)?.host ?? source.url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            enabled: controller.resolvingSource.value == null,
            onTap: () async {
              final resolved = await controller.resolveSource(source);
              if (!context.mounted) return;
              if (resolved == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      controller.resolveError.value?.toString() ??
                          'Unable to resolve this source.',
                    ),
                  ),
                );
                return;
              }

              final episode = controller.selectedEpisode.value;
              final details = controller.details.value;
              final episodeTitle =
                  episode?.title ??
                  (episode?.number == null
                      ? 'Episode'
                      : 'Episode ${episode!.number}');
              context.pushNamed(
                'player',
                extra: PlayerRouteArguments(
                  sourceUrl: resolved.url,
                  headers: resolved.headers,
                  contentTitle: details?.title ?? 'Now playing',
                  episodeTitle: episodeTitle,
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
