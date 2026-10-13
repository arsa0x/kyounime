import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/anime/pages/stream/_video_player.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:kyounime/domain/models/anime_model.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/features/anime/pages/stream/_select_mirror.dart';

class AnimeStreamPage extends ConsumerStatefulWidget {
  const AnimeStreamPage({
    super.key,
    required this.detail,
    required this.episodeId,
    required this.index,
  });

  final String episodeId;
  final AnimeDetailModel detail;
  final int index;

  @override
  ConsumerState<AnimeStreamPage> createState() => _AnimeStreamPageState();
}

class _AnimeStreamPageState extends ConsumerState<AnimeStreamPage> {
  AnimeVideoSourceModel? _selectedSource;
  ResolvedAnimeStreamModel? _resolvedStream;

  bool _isResolving = false;
  Object? _resolveError;

  Future<void> _playSelectedSource() async {
    final source = _selectedSource;

    if (source == null || _isResolving) return;

    setState(() {
      _isResolving = true;
      _resolveError = null;
      _resolvedStream = null;
    });

    try {
      final stream = await ref
          .read(animeRepositoryProvider)
          .resolveStream(kind: widget.detail.source, streamSource: source);

      if (!mounted) return;

      setState(() {
        _resolvedStream = stream;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _resolveError = error;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isResolving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final params = AnimeStreamFetchParam(
      episodeId: widget.episodeId,
      kind: widget.detail.source,
      index: widget.index,
    );

    final streamSources = ref.watch(getStreamSourcesAnimeProvider(params));

    debugPrint("STREAM: ${_resolvedStream?.url}");
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(context, Theme.of(context).colorScheme, widget.detail),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_resolvedStream case final stream?)
                    AnimeVideoPlayer(stream: stream)
                  else
                    const AspectRatio(
                      aspectRatio: 16 / 9,
                      child: ColoredBox(
                        color: Colors.black,
                        child: Center(
                          child: Icon(
                            LucideIcons.play,
                            color: Colors.white,
                            size: 48,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 16),

                  streamSources.when(
                    data: (data) {
                      return SelectMirror(
                        sources: data.sources,
                        onSelected: (source) {
                          setState(() {
                            _selectedSource = source;
                            _resolvedStream = null;
                            _resolveError = null;
                          });

                          ref
                              .read(selectedSourceProvider.notifier)
                              .select(source);
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, stackTrace) =>
                        Text('Gagal mengambil daftar mirror: $error'),
                  ),

                  const SizedBox(height: 16),

                  FilledButton.icon(
                    onPressed: _isResolving || _selectedSource == null
                        ? null
                        : _playSelectedSource,
                    icon: _isResolving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.play),
                    label: Text(_isResolving ? 'Memuat video...' : 'Tonton'),
                  ),

                  if (_resolveError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Gagal memuat video: $_resolveError',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    ColorScheme colors,
    AnimeDetailModel? detail,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => context.pop(),
            icon: const Icon(LucideIcons.chevronLeft, size: 22),
          ),
          Expanded(
            child: Text(
              detail?.title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:go_router/go_router.dart';
// import 'package:lucide_icons_flutter/lucide_icons.dart';
// import 'package:kyounime/domain/models/anime_model.dart';
// import 'package:kyounime/providers/anime_repository_provider.dart';
// import 'package:kyounime/features/anime/pages/stream/_select_mirror.dart';

// class AnimeStreamPage extends ConsumerWidget {
//   const AnimeStreamPage({
//     super.key,
//     required this.detail,
//     required this.episodeId,
//     required this.index,
//   });

//   final String episodeId;
//   final AnimeDetailModel detail;
//   final int index;

//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final colors = Theme.of(context).colorScheme;

//     final params = AnimeStreamFetchParam(
//       episodeId: episodeId,
//       kind: detail.source,
//       index: index,
//     );

//     final streamSources = ref.watch(getStreamSourcesAnimeProvider(params));
//     return Scaffold(
//       body: SafeArea(
//         child: Column(
//           children: [
//             _buildTopBar(context, colors, detail),

//             streamSources.when(
//               data: (data) => SelectMirror(
//                 sources: data.sources,
//                 onSelected: (source) {
//                   ref.read(selectedSourceProvider.notifier).select(source);
//                 },
//               ),
//               error: (error, stackTrace) => Text(error.toString()),
//               loading: () => CircularProgressIndicator(),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _buildTopBar(
//     BuildContext context,
//     ColorScheme colors,
//     AnimeDetailModel? detail,
//   ) {
//     return Padding(
//       padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
//       child: Row(
//         children: [
//           IconButton(
//             tooltip: 'Back',
//             onPressed: () => context.pop(),
//             icon: const Icon(LucideIcons.chevronLeft, size: 22),
//           ),
//           Expanded(
//             child: Text(
//               detail?.title ?? '',
//               maxLines: 1,
//               overflow: TextOverflow.ellipsis,
//               style: TextStyle(
//                 color: colors.onSurface,
//                 fontSize: 14,
//                 fontWeight: FontWeight.w600,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
