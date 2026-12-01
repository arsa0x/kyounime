import 'dart:async';

import 'package:kyounime/features/extensions/shared/content_entry_controller.dart';
import 'package:kyounime/features/extensions/shared/extension_image.dart';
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

class _ReaderPageState extends State<ReaderPage> {
  late final ContentEntryController _entryController;

  @override
  void initState() {
    super.initState();
    final args = widget.arguments;
    _entryController = ContentEntryController(
      extensionId: args.extensionId,
      contentId: args.contentId,
      episodeId: args.chapterId,
    );
    unawaited(_entryController.initialize());
  }

  @override
  void dispose() {
    _entryController.cancelPendingRequest();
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
      ),
      body: SignalBuilder(
        builder: (context) {
          final sources = _entryController.sources.value;
          if (_entryController.isLoading.value && sources.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_entryController.error.value != null && sources.isEmpty) {
            return _ReaderFailureView(
              message: _entryController.error.value.toString(),
              onRetry: _entryController.initialize,
            );
          }
          if (sources.isEmpty) {
            return _ReaderFailureView(
              message: 'No chapter pages were returned by this source.',
              onRetry: _entryController.initialize,
            );
          }

          return ListView.builder(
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
                      source.label ?? 'Page ${index + 1} of ${sources.length}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.overlay1,
                      ),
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
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _ReaderFailureView extends StatelessWidget {
  const _ReaderFailureView({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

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
          const SizedBox(height: 14),
          FilledButton.tonal(
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}
