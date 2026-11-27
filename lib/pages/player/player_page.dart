import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// Data passed from an episode's media source to the player route.
///
/// Kept in [GoRouterState.extra] so request headers do not end up in URLs.
class PlayerRouteArguments {
  const PlayerRouteArguments({
    required this.sourceUrl,
    required this.headers,
    required this.contentTitle,
    required this.episodeTitle,
  });

  final String sourceUrl;
  final Map<String, String> headers;
  final String contentTitle;
  final String episodeTitle;
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({required this.arguments, super.key});

  final PlayerRouteArguments arguments;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final VideoPlayerController _controller;
  Object? _initializationError;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.arguments.sourceUrl),
      httpHeaders: widget.arguments.headers,
    );
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      await _controller.play();
    } catch (error) {
      if (!mounted) return;
      setState(() => _initializationError = error);
    }
  }

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _seekBy(Duration offset) async {
    final value = _controller.value;
    if (!value.isInitialized) return;

    final target = value.position + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : target > value.duration
        ? value.duration
        : target;
    await _controller.seekTo(bounded);
  }

  Future<void> _togglePlayback() async {
    final value = _controller.value;
    if (!value.isInitialized) return;

    if (value.isCompleted) {
      await _controller.seekTo(Duration.zero);
    }
    if (value.isPlaying) {
      await _controller.pause();
    } else {
      await _controller.play();
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${twoDigits(minutes)}:${twoDigits(seconds)}';
    }
    return '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.arguments.contentTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              widget.arguments.episodeTitle,
              style: Theme.of(context).textTheme.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ColoredBox(
            color: Colors.black,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _buildVideo(),
            ),
          ),
          if (_initializationError != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.error_outline, size: 36),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to play this media source.',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _initializationError.toString(),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: _controller,
              builder: (context, value, _) {
                if (value.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      value.errorDescription ?? 'Playback failed.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                if (!value.isInitialized) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final durationMs = value.duration.inMilliseconds;
                final positionMs = value.position.inMilliseconds
                    .clamp(0, durationMs)
                    .toDouble();
                final hasDuration = durationMs > 0;

                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    children: [
                      Slider(
                        value: hasDuration ? positionMs : 0,
                        max: hasDuration ? durationMs.toDouble() : 1,
                        onChanged: hasDuration
                            ? (position) => _controller.seekTo(
                                Duration(milliseconds: position.round()),
                              )
                            : null,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_formatDuration(value.position)),
                          Text(_formatDuration(value.duration)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Back 10 seconds',
                            onPressed: () => _seekBy(
                              const Duration(seconds: -10),
                            ),
                            icon: const Icon(Icons.replay_10),
                            iconSize: 32,
                          ),
                          const SizedBox(width: 20),
                          IconButton.filled(
                            tooltip: value.isPlaying ? 'Pause' : 'Play',
                            onPressed: _togglePlayback,
                            icon: Icon(
                              value.isPlaying
                                  ? Icons.pause
                                  : Icons.play_arrow,
                            ),
                            iconSize: 32,
                          ),
                          const SizedBox(width: 20),
                          IconButton(
                            tooltip: 'Forward 10 seconds',
                            onPressed: () =>
                                _seekBy(const Duration(seconds: 10)),
                            icon: const Icon(Icons.forward_10),
                            iconSize: 32,
                          ),
                        ],
                      ),
                      if (value.isBuffering)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildVideo() {
    if (_initializationError != null) {
      return const Center(
        child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
      );
    }

    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        if (value.hasError) {
          return const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 48,
            ),
          );
        }
        if (!value.isInitialized) {
          return const Center(child: CircularProgressIndicator());
        }
        final ratio = value.aspectRatio > 0 ? value.aspectRatio : 16 / 9;
        return Center(
          child: AspectRatio(
            aspectRatio: ratio,
            child: VideoPlayer(_controller),
          ),
        );
      },
    );
  }
}
