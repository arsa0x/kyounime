import 'dart:async';

import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/core/preferences/app_preferences.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';
import 'package:kyounime/features/content/controllers/content_entry_controller.dart';
import 'package:kyounime/features/progress/data/content_progress.dart';
import 'package:kyounime/features/progress/data/content_progress_repository.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';
import 'package:video_player/video_player.dart';

class PlayerRouteArguments {
  const PlayerRouteArguments({
    required this.extensionId,
    required this.contentId,
    required this.episodeId,
    required this.contentTitle,
    required this.episodeTitle,
  });

  final String extensionId;
  final String contentId;
  final String episodeId;
  final String contentTitle;
  final String episodeTitle;
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({required this.arguments, super.key});

  final PlayerRouteArguments arguments;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with WidgetsBindingObserver {
  late final ContentEntryController _entryController;
  VideoPlayerController? _videoController;
  Object? _playbackError;
  int _selectedSourceIndex = 0;
  int _playRequestVersion = 0;
  int _lastSavedPositionMs = 0;
  bool _wasPlaying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final args = widget.arguments;
    _entryController = ContentEntryController(
      extensionId: args.extensionId,
      contentId: args.contentId,
      episodeId: args.episodeId,
    );
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    _playRequestVersion++;
    _entryController.cancelPendingRequest();
    await _savePlaybackProgress(force: true);
    await _disposeVideoController();
    if (!mounted) return;

    setState(() {
      _playbackError = null;
      _selectedSourceIndex = 0;
    });

    await _entryController.initialize();
    if (!mounted || _entryController.sources.value.isEmpty) return;
    await _playSource(_entryController.sources.value.first, 0);
  }

  Future<void> _playSource(rust.MediaSource source, int index) async {
    final requestVersion = ++_playRequestVersion;
    await _savePlaybackProgress(force: true);
    if (!mounted || requestVersion != _playRequestVersion) return;
    final previous = _videoController;
    setState(() {
      _selectedSourceIndex = index;
      _playbackError = null;
      _videoController = null;
    });
    if (previous != null) await previous.dispose();
    if (!mounted || requestVersion != _playRequestVersion) return;

    final resolved = await _entryController.resolveSource(source);
    if (!mounted || requestVersion != _playRequestVersion) return;
    if (resolved == null) {
      setState(() {
        _playbackError =
            _entryController.resolveError.value ??
            StateError('Unable to resolve this stream.');
      });
      return;
    }

    VideoPlayerController? nextController;
    try {
      nextController = VideoPlayerController.networkUrl(
        Uri.parse(resolved.url),
        httpHeaders: resolved.headers,
      );
      await nextController.initialize();
      final playbackSpeed =
          AppPreferencesController.instance.preferences.value.playbackSpeed;
      await nextController.setPlaybackSpeed(playbackSpeed);
      if (!mounted || requestVersion != _playRequestVersion) {
        await nextController.dispose();
        return;
      }

      final previous = _videoController;
      setState(() => _videoController = nextController);
      if (previous != null) await previous.dispose();

      await _restorePlaybackPosition(nextController);
      if (!mounted || requestVersion != _playRequestVersion) {
        await nextController.dispose();
        return;
      }

      nextController.addListener(_handlePlaybackProgress);
      await nextController.play();
    } catch (cause) {
      if (nextController != null &&
          !identical(nextController, _videoController)) {
        await nextController.dispose();
      }
      if (!mounted || requestVersion != _playRequestVersion) return;
      setState(() {
        _playbackError = ContentFailure.from(
          cause,
          operation: ContentOperation.resolveMedia,
          sourceId: widget.arguments.extensionId,
        );
      });
    }
  }

  Future<void> _restorePlaybackPosition(
    VideoPlayerController controller,
  ) async {
    final args = widget.arguments;
    ContentProgress? progress;
    try {
      progress = await ContentProgressRepository.instance.getEntry(
        extensionId: args.extensionId,
        contentId: args.contentId,
        entryId: args.episodeId,
        kind: ProgressKind.watch,
      );
    } catch (_) {
      return;
    }
    if (!mounted || !identical(_videoController, controller)) return;

    final durationMs = controller.value.duration.inMilliseconds;
    if (progress == null ||
        progress.isCompleted ||
        progress.positionMs <= 0 ||
        (durationMs > 0 && progress.positionMs >= durationMs - 3000)) {
      _lastSavedPositionMs = 0;
      return;
    }

    await controller.seekTo(Duration(milliseconds: progress.positionMs));
    _lastSavedPositionMs = progress.positionMs;
  }

  void _handlePlaybackProgress() {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    final value = controller.value;
    final positionMs = value.position.inMilliseconds;
    if (positionMs <= 0 && !value.isCompleted) return;
    final wasPlaying = _wasPlaying;
    _wasPlaying = value.isPlaying;
    final shouldSave =
        (value.isCompleted && positionMs != _lastSavedPositionMs) ||
        (wasPlaying && !value.isPlaying) ||
        (positionMs - _lastSavedPositionMs).abs() >= 10000;
    if (!shouldSave) return;

    _lastSavedPositionMs = positionMs;
    unawaited(_savePlaybackProgress(force: true));
  }

  Future<void> _savePlaybackProgress({bool force = false}) async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    final value = controller.value;
    final positionMs = value.position.inMilliseconds;
    final durationMs = value.duration.inMilliseconds;
    if (positionMs <= 0 && !value.isCompleted) return;
    if (!force &&
        (positionMs - _lastSavedPositionMs).abs() < 10000 &&
        !value.isCompleted) {
      return;
    }

    final args = widget.arguments;
    final completed =
        value.isCompleted || (durationMs > 0 && positionMs / durationMs >= 0.9);
    try {
      await ContentProgressRepository.instance.save(
        ContentProgress(
          extensionId: args.extensionId,
          contentId: args.contentId,
          entryId: args.episodeId,
          kind: ProgressKind.watch,
          contentTitle: args.contentTitle,
          entryTitle: args.episodeTitle,
          positionMs: positionMs,
          durationMs: durationMs,
          isCompleted: completed,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      _lastSavedPositionMs = positionMs;
    } catch (_) {
      // Playback should continue even when local progress storage fails.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_savePlaybackProgress(force: true));
      final controller = _videoController;
      if (controller != null && controller.value.isPlaying) {
        unawaited(controller.pause());
      }
    }
  }

  Future<void> _disposeVideoController() async {
    final current = _videoController;
    _videoController = null;
    if (current != null) await current.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_savePlaybackProgress(force: true));
    _playRequestVersion++;
    _entryController.dispose();
    final current = _videoController;
    if (current != null) unawaited(current.dispose());
    super.dispose();
  }

  Future<void> _seekBy(Duration offset) async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    final value = controller.value;
    final target = value.position + offset;
    final bounded = target < Duration.zero
        ? Duration.zero
        : target > value.duration
        ? value.duration
        : target;
    await controller.seekTo(bounded);
  }

  Future<void> _setPlaybackSpeed(double speed) async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    await AppPreferencesController.instance.setPlaybackSpeed(speed);
    await controller.setPlaybackSpeed(speed);
  }

  Future<void> _togglePlayback() async {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;

    final value = controller.value;
    if (value.isCompleted) await controller.seekTo(Duration.zero);
    if (value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) return '$hours:${twoDigits(minutes)}:${twoDigits(seconds)}';
    return '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.arguments;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              args.contentTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              args.episodeTitle,
              style: Theme.of(context).textTheme.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: SignalBuilder(
        builder: (context) {
          final sources = _entryController.sources.value;
          final isLoadingSources = _entryController.isLoading.value;
          final sourceError = _entryController.error.value;

          if (isLoadingSources && sources.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (sourceError != null && sources.isEmpty) {
            return _FailureView(
              message: sourceError.toString(),
              onRetry: sourceError is ContentFailure && !sourceError.retryable
                  ? null
                  : _initialize,
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              ColoredBox(
                color: Colors.black,
                child: AspectRatio(aspectRatio: 16 / 9, child: _buildVideo()),
              ),
              if (_playbackError != null)
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Text(
                        _playbackError.toString(),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      FilledButton.tonal(
                        onPressed: _selectedSourceIndex < sources.length &&
                                !(_playbackError is ContentFailure &&
                                    !(_playbackError! as ContentFailure).retryable)
                            ? () => _playSource(
                                sources[_selectedSourceIndex],
                                _selectedSourceIndex,
                              )
                            : _playbackError is ContentFailure
                            ? null
                            : _initialize,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              if (sources.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                  child: Text(
                    'Streaming servers',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var index = 0; index < sources.length; index++)
                        _ServerButton(
                          source: sources[index],
                          selected: index == _selectedSourceIndex,
                          enabled: !_entryController.isResolving.value,
                          onTap: () => _playSource(sources[index], index),
                        ),
                    ],
                  ),
                ),
              ],
              if (_entryController.isResolving.value)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_videoController case final controller?)
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: controller,
                  builder: (context, value, _) {
                    if (!value.isInitialized) return const SizedBox.shrink();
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
                                ? (position) => controller.seekTo(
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
                                onPressed: () =>
                                    _seekBy(const Duration(seconds: -10)),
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
                              const SizedBox(width: 20),
                              PopupMenuButton<double>(
                                tooltip: 'Playback speed',
                                initialValue: value.playbackSpeed,
                                onSelected: _setPlaybackSpeed,
                                itemBuilder: (context) => [
                                  for (final speed in AppPreferences.playbackSpeeds)
                                    PopupMenuItem(
                                      value: speed,
                                      child: Text(
                                        speed == 1 ? 'Normal' : '${speed}x',
                                      ),
                                    ),
                                ],
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Text(
                                    '${value.playbackSpeed}x',
                                    style: Theme.of(context).textTheme.labelLarge,
                                  ),
                                ),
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
          );
        },
      ),
    );
  }

  Widget _buildVideo() {
    if (_playbackError != null) {
      return const Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: Colors.white54,
          size: 48,
        ),
      );
    }
    final controller = _videoController;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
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
            child: VideoPlayer(controller),
          ),
        );
      },
    );
  }
}

class _ServerButton extends StatelessWidget {
  const _ServerButton({
    required this.source,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final rust.MediaSource source;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: enabled ? onTap : null,
    style: TextButton.styleFrom(
      backgroundColor: selected ? AppColors.surface0 : AppColors.mantle,
      foregroundColor: selected ? AppColors.text : AppColors.subtext1,
    ),
    child: Text(source.label ?? 'Server'),
  );
}

class _FailureView extends StatelessWidget {
  const _FailureView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 38),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ],
      ),
    ),
  );
}
