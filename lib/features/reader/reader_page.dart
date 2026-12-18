import 'dart:async';

import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/core/preferences/app_preferences.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';
import 'package:kyounime/features/content/controllers/content_entry_controller.dart';
import 'package:kyounime/features/progress/data/content_progress.dart';
import 'package:kyounime/features/progress/data/content_progress_repository.dart';
import 'package:kyounime/shared/widgets/extension_image.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class ReaderRouteArguments {
  const ReaderRouteArguments({
    required this.extensionId,
    required this.contentId,
    required this.chapterId,
    required this.contentTitle,
    required this.chapterTitle,
  });

  final String extensionId;
  final String contentId;
  final String chapterId;
  final String contentTitle;
  final String chapterTitle;
}

class ReaderPage extends StatefulWidget {
  const ReaderPage({required this.arguments, super.key});

  final ReaderRouteArguments arguments;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> with WidgetsBindingObserver {
  late final ContentEntryController _entryController;
  late ScrollController _scrollController;
  Timer? _progressDebounce;
  bool _progressReady = false;
  ReaderPageSpacing _pageSpacing =
      AppPreferencesController.instance.preferences.value.readerPageSpacing;
  double? _pendingRestoreOffset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController = ScrollController()..addListener(_onScroll);
    final args = widget.arguments;
    _entryController = ContentEntryController(
      extensionId: args.extensionId,
      contentId: args.contentId,
      episodeId: args.chapterId,
    );
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await _entryController.initialize();
    if (!mounted) return;

    final args = widget.arguments;
    ContentProgress? progress;
    try {
      progress = await ContentProgressRepository.instance.getEntry(
        extensionId: args.extensionId,
        contentId: args.contentId,
        entryId: args.chapterId,
        kind: ProgressKind.read,
      );
    } catch (_) {
      progress = null;
    }
    if (!mounted) return;

    if (!_progressReady) {
      final restoreOffset = progress == null || progress.isCompleted
          ? 0.0
          : progress.scrollOffset;
      _pendingRestoreOffset = restoreOffset > 0 ? restoreOffset : null;
      _scrollController
        ..removeListener(_onScroll)
        ..dispose();
      _scrollController = ScrollController(initialScrollOffset: restoreOffset)
        ..addListener(_onScroll);
    }
    setState(() => _progressReady = true);
  }

  bool _handleScrollMetrics(ScrollMetricsNotification notification) {
    final target = _pendingRestoreOffset;
    if (target == null || !_scrollController.hasClients) return false;

    final maxExtent = notification.metrics.maxScrollExtent;
    final nextOffset = target.clamp(0.0, maxExtent).toDouble();
    if ((notification.metrics.pixels - nextOffset).abs() > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final bounded = target
            .clamp(0.0, _scrollController.position.maxScrollExtent)
            .toDouble();
        if ((_scrollController.position.pixels - bounded).abs() > 1) {
          _scrollController.jumpTo(bounded);
        }
      });
    }
    if (maxExtent >= target) _pendingRestoreOffset = null;
    return false;
  }

  void _onScroll() {
    if (!_progressReady || !_scrollController.hasClients) return;
    _progressDebounce?.cancel();
    _progressDebounce = Timer(
      const Duration(seconds: 1),
      () => unawaited(_saveReadProgress()),
    );
  }

  Future<void> _setPageSpacing(ReaderPageSpacing spacing) async {
    await AppPreferencesController.instance.setReaderPageSpacing(spacing);
    if (mounted) setState(() => _pageSpacing = spacing);
  }

  Future<void> _saveReadProgress() async {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final args = widget.arguments;
    try {
      await ContentProgressRepository.instance.save(
        ContentProgress(
          extensionId: args.extensionId,
          contentId: args.contentId,
          entryId: args.chapterId,
          kind: ProgressKind.read,
          contentTitle: args.contentTitle,
          entryTitle: args.chapterTitle,
          scrollOffset: position.pixels,
          isCompleted:
              position.maxScrollExtent > 0 &&
              position.extentAfter <= 80 &&
              position.pixels > 0,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    } catch (_) {
      // Reading should continue even when local progress storage fails.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _progressDebounce?.cancel();
      unawaited(_saveReadProgress());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressDebounce?.cancel();
    unawaited(_saveReadProgress());
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _entryController.dispose();
    super.dispose();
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
              args.chapterTitle,
              style: Theme.of(context).textTheme.labelSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          PopupMenuButton<ReaderPageSpacing>(
            tooltip: 'Page spacing',
            initialValue: _pageSpacing,
            onSelected: _setPageSpacing,
            itemBuilder: (context) => [
              for (final spacing in ReaderPageSpacing.values)
                PopupMenuItem(
                  value: spacing,
                  child: Text(spacing.label),
                ),
            ],
            icon: const Icon(Icons.space_bar_outlined),
          ),
        ],
      ),
      body: SignalBuilder(
        builder: (context) {
          final sources = _entryController.sources.value;
          if (!_progressReady) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_entryController.isLoading.value && sources.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_entryController.error.value != null && sources.isEmpty) {
            final failure = _entryController.error.value;
            return _ReaderFailureView(
              message: failure.toString(),
              onRetry: failure is ContentFailure && !failure.retryable
                  ? null
                  : _initialize,
            );
          }
          if (sources.isEmpty) {
            return _ReaderFailureView(
              message: 'No chapter pages were returned by this source.',
              onRetry: _initialize,
            );
          }

          return NotificationListener<ScrollMetricsNotification>(
            onNotification: _handleScrollMetrics,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
              itemCount: sources.length,
              itemBuilder: (context, index) {
                final source = sources[index];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Text(
                        source.label ??
                            'Page ${index + 1} of ${sources.length}',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: AppColors.overlay1),
                      ),
                    ),
                    ExtensionImage(
                      extensionId: args.extensionId,
                      url: source.url,
                      headers: source.headers,
                      width: double.infinity,
                      fit: BoxFit.fitWidth,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const SizedBox(
                          height: 260,
                          child: Center(child: CircularProgressIndicator()),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(18),
                        color: AppColors.mantle,
                        child: Column(
                          children: [
                            const Icon(
                              Icons.broken_image_outlined,
                              color: AppColors.overlay1,
                              size: 30,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Unable to load page ${index + 1}.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (index < sources.length - 1)
                      SizedBox(height: _pageSpacing.gap),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ReaderFailureView extends StatelessWidget {
  const _ReaderFailureView({required this.message, required this.onRetry});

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
