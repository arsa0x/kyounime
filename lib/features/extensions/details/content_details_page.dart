import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:kyounime/features/player/player_page.dart';

import 'content_details_controller.dart';

class ContentDetailsPage extends StatefulWidget {
  const ContentDetailsPage({
    required this.extensionId,
    required this.contentId,
    required this.contentKind,
    super.key,
  });

  final String extensionId;
  final String contentId;
  final rust.ContentKind contentKind;

  @override
  State<ContentDetailsPage> createState() => _ContentDetailsPageState();
}

class _ContentDetailsPageState extends State<ContentDetailsPage> {
  late final ContentDetailsController controller;

  bool get isManga => widget.contentKind == rust.ContentKind.manga;

  @override
  void initState() {
    super.initState();
    controller = ContentDetailsController(
      extensionId: widget.extensionId,
      contentId: widget.contentId,
    );
    unawaited(controller.initialize());
  }

  @override
  Widget build(BuildContext context) {
    final entryLabel = isManga ? 'Chapters' : 'Episodes';
    return Scaffold(
      appBar: AppBar(
        title: SignalBuilder(
          builder: (context) =>
              Text(controller.details.value?.title ?? 'Details'),
        ),
      ),
      body: SignalBuilder(
        builder: (context) {
          final details = controller.details.value;
          if (controller.isLoading.value && details == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (details == null) {
            return _FailurePanel(
              message:
                  controller.error.value?.toString() ?? 'Content not found.',
              onRetry: controller.initialize,
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 116,
                    height: 164,
                    child: details.cover == null
                        ? const Card(
                            child: Icon(Icons.image_outlined, size: 36),
                          )
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              details.cover!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          details.title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (details.status case final status?)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('Status: $status'),
                          ),
                        if (details.genres.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(details.genres.join(' · ')),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if (details.description case final description?)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(description),
                ),
              Text(entryLabel, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              _EpisodeSection(
                controller: controller,
                episodes: details.episodes,
                isManga: isManga,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EpisodeSection extends StatelessWidget {
  const _EpisodeSection({
    required this.controller,
    required this.episodes,
    required this.isManga,
  });

  final ContentDetailsController controller;
  final List<rust.Episode> episodes;
  final bool isManga;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final episode in episodes)
          Card(
            child: ListTile(
              selected: controller.selectedEpisode.value?.id == episode.id,
              title: Text(
                episode.title ??
                    (episode.number == null
                        ? episode.id
                        : '${isManga ? 'Chapter' : 'Episode'} ${episode.number}'),
              ),
              subtitle: episode.date == null ? null : Text(episode.date!),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => controller.selectEpisode(episode),
            ),
          ),
        if (controller.selectedEpisode.value != null) ...[
          const SizedBox(height: 20),
          Text(
            isManga ? 'Chapter pages' : 'Available media sources',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _MediaSection(controller: controller, isManga: isManga),
        ],
      ],
    );
  }
}

class _MediaSection extends StatelessWidget {
  const _MediaSection({required this.controller, required this.isManga});

  final ContentDetailsController controller;
  final bool isManga;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        if (!controller.supportsMedia) {
          return const Text('This source does not provide media for entries.');
        }
        if (controller.isLoadingSources.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.sourceError.value != null) {
          return _FailurePanel(
            message: controller.sourceError.value.toString(),
            onRetry: () {
              final selected = controller.selectedEpisode.value;
              if (selected != null) controller.selectEpisode(selected);
            },
          );
        }
        final sources = controller.mediaSources.value;
        if (sources.isEmpty) return const Text('No media sources found.');

        if (isManga) {
          return Column(
            children: [
              for (final source in sources)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Image.network(
                    source.url,
                    headers: source.headers,
                    errorBuilder: (_, _, _) => ListTile(
                      leading: const Icon(Icons.broken_image_outlined),
                      title: Text(source.label ?? source.url),
                    ),
                  ),
                ),
            ],
          );
        }

        return Column(
          children: [
            for (final source in sources)
              Card(
                child: ListTile(
                  leading: controller.resolvingSource.value == source
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_circle_outline),
                  title: Text(source.label ?? 'Media source'),
                  subtitle: Text(
                    source.url,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  enabled: controller.resolvingSource.value == null,
                  onTap: () async {
                    final resolved = await controller.resolveSource(source);
                    if (!context.mounted) return;
                    if (resolved == null) {
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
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
                    final contentTitle =
                        controller.details.value?.title ?? 'Now playing';
                    final episodeTitle =
                        episode?.title ??
                        (episode == null || episode.number == null
                            ? 'Episode'
                            : 'Episode ${episode.number}');
                    context.pushNamed(
                      'player',
                      extra: PlayerRouteArguments(
                        sourceUrl: resolved.url,
                        headers: resolved.headers,
                        contentTitle: contentTitle,
                        episodeTitle: episodeTitle,
                      ),
                    );
                  },
                  trailing: IconButton(
                    tooltip: 'Copy URL',
                    icon: const Icon(Icons.copy),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: source.url));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Media URL copied.')),
                        );
                      }
                    },
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FailurePanel extends StatelessWidget {
  const _FailurePanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
