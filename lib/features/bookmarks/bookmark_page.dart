import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/features/bookmarks/controllers/bookmark_controller.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/shared/widgets/extension_image.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust_types;
import 'package:kyounime/src/rust/persistence/bookmarks.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class BookmarkPage extends StatefulWidget {
  const BookmarkPage({super.key});

  @override
  State<BookmarkPage> createState() => _BookmarkPageState();
}

class _BookmarkPageState extends State<BookmarkPage> {
  late final BookmarkController controller;

  @override
  void initState() {
    super.initState();
    controller = BookmarkController();
    unawaited(controller.initialize());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _remove(rust.Bookmark bookmark) async {
    try {
      await controller.remove(bookmark);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Removed from library.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Could not remove bookmark: $error')));
      }
    }
  }

  Future<void> _open(rust.Bookmark bookmark) async {
    await context.pushNamed(
      'content-details',
      pathParameters: {
        'extensionId': bookmark.extensionId,
        'contentId': bookmark.contentId,
      },
      queryParameters: {'kind': bookmark.contentKind.name},
    );
    if (mounted) await controller.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved'),
        actions: [
          IconButton(
            tooltip: 'Refresh library',
            onPressed: () => unawaited(controller.initialize()),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SignalBuilder(
        builder: (context) {
          final bookmarks = controller.bookmarks.value;
          if (controller.isLoading.value && bookmarks.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (controller.error.value != null && bookmarks.isEmpty) {
            return _LibraryMessage(
              icon: Icons.error_outline_rounded,
              title: 'Could not load your library',
              message: controller.error.value.toString(),
              action: TextButton(
                onPressed: () => unawaited(controller.initialize()),
                child: const Text('Try again'),
              ),
            );
          }

          if (bookmarks.isEmpty) {
            return const _LibraryMessage(
              icon: Icons.bookmark_border_rounded,
              title: 'Your library is empty',
              message: 'Anime and manga you save will appear here.',
            );
          }

          return RefreshIndicator(
            onRefresh: controller.initialize,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: bookmarks.length,
              separatorBuilder: (_, _) => const Divider(
                height: 1,
                color: AppColors.surface0,
              ),
              itemBuilder: (context, index) {
                final bookmark = bookmarks[index];
                return _BookmarkTile(
                  bookmark: bookmark,
                  onTap: () => _open(bookmark),
                  onRemove: () => _remove(bookmark),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _BookmarkTile extends StatelessWidget {
  const _BookmarkTile({
    required this.bookmark,
    required this.onTap,
    required this.onRemove,
  });

  final rust.Bookmark bookmark;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isManga = bookmark.contentKind == rust_types.ContentKind.manga;
    final kindLabel = isManga ? 'Manga' : 'Anime';
    final fallbackIcon = isManga
        ? Icons.menu_book_outlined
        : Icons.movie_outlined;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 76,
                  height: 104,
                  child: bookmark.poster == null
                      ? _PosterFallback(icon: fallbackIcon)
                      : ExtensionImage(
                          extensionId: bookmark.extensionId,
                          url: bookmark.poster!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              _PosterFallback(icon: fallbackIcon),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bookmark.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      bookmark.extensionId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.subtext0,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      kindLabel,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.overlay1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Remove bookmark',
            onPressed: onRemove,
            icon: const Icon(Icons.bookmark_remove_outlined),
          ),
        ],
      ),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surface0,
    child: Center(
      child: Icon(icon, color: AppColors.overlay1, size: 26),
    ),
  );
}

class _LibraryMessage extends StatelessWidget {
  const _LibraryMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 42, color: AppColors.overlay1),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.subtext0,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            action!,
          ],
        ],
      ),
    ),
  );
}
