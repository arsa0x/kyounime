import 'package:go_router/go_router.dart';
import 'package:kyounime/shared/widgets/extension_image.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class _DetailsAppBar extends StatelessWidget {
  const _DetailsAppBar({
    required this.onBack,
    required this.onBookmark,
    required this.isBookmarked,
    required this.isBookmarkLoading,
  });

  final VoidCallback onBack;
  final VoidCallback onBookmark;
  final bool isBookmarked;
  final bool isBookmarkLoading;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: kToolbarHeight,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _RoundActionButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onPressed: onBack,
          ),
          _RoundActionButton(
            icon: isBookmarked
                ? Icons.bookmark_rounded
                : Icons.bookmark_add_outlined,
            tooltip: isBookmarked ? 'Remove from library' : 'Save to library',
            onPressed: isBookmarkLoading ? null : onBookmark,
            loading: isBookmarkLoading,
          ),
        ],
      ),
    ),
  );
}

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.loading = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null,
    label: tooltip,
    child: SizedBox.square(
      dimension: 32,
      child: Material(
        color: AppColors.crust.withValues(alpha: 0.88),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: Center(
            child: loading
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(icon, color: AppColors.text, size: 21),
          ),
        ),
      ),
    ),
  );
}

class ContentDetailsHero extends StatelessWidget {
  const ContentDetailsHero({
    super.key,
    required this.extensionId,
    required this.poster,
    required this.banner,
    required this.title,
    required this.kindLabel,
    required this.status,
    required this.isBookmarked,
    required this.isBookmarkLoading,
    required this.onBookmark,
  });

  final String extensionId;
  final String? poster;
  final String? banner;
  final String title;
  final String kindLabel;
  final String? status;
  final bool isBookmarked;
  final bool isBookmarkLoading;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 250,
    child: Stack(
      fit: StackFit.expand,
      children: [
        _BackdropImage(
          extensionId: extensionId,
          bannerUrl: banner,
          posterUrl: poster,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _DetailsAppBar(
            onBack: () => context.pop(),
            onBookmark: onBookmark,
            isBookmarked: isBookmarked,
            isBookmarkLoading: isBookmarkLoading,
          ),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 14,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Poster(extensionId: extensionId, url: poster),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        kindLabel,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: AppColors.lavender,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      if (status != null) ...[
                        const SizedBox(height: 8),
                        _StatusPill(status: status!),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _BackdropImage extends StatelessWidget {
  const _BackdropImage({
    required this.extensionId,
    required this.bannerUrl,
    required this.posterUrl,
  });

  final String extensionId;
  final String? bannerUrl;
  final String? posterUrl;

  @override
  Widget build(BuildContext context) {
    final imageUrl = bannerUrl ?? posterUrl;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (imageUrl != null)
          ExtensionImage(
            extensionId: extensionId,
            url: imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: AppColors.mantle),
          )
        else
          const ColoredBox(color: AppColors.mantle),

        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppColors.crust.withValues(alpha: 0.18),
                AppColors.crust.withValues(alpha: 0.48),
                AppColors.crust,
              ],
              stops: const [0, 0.52, 1],
            ),
          ),
        ),
      ],
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.extensionId, required this.url});
  final String extensionId;
  final String? url;

  @override
  Widget build(BuildContext context) => Container(
    width: 112,
    height: 158,
    decoration: BoxDecoration(
      color: AppColors.surface0,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.28),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: url == null
        ? const Icon(Icons.image_outlined, size: 36, color: AppColors.overlay1)
        : ExtensionImage(
            extensionId: extensionId,
            url: url!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface0,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        status,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.green),
      ),
    ),
  );
}

class ContentGenreChip extends StatelessWidget {
  const ContentGenreChip({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.mantle,
      border: Border.all(color: AppColors.surface0),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: AppColors.subtext1),
      ),
    ),
  );
}

class ContentOverviewSection extends StatelessWidget {
  const ContentOverviewSection({
    super.key,
    required this.description,
    required this.status,
    required this.genres,
    required this.sourceName,
    required this.sourceUrl,
    required this.entryCount,
    required this.isManga,
  });

  final String? description;
  final String? status;
  final List<String> genres;
  final String? sourceName;
  final String? sourceUrl;
  final int entryCount;
  final bool isManga;

  @override
  Widget build(BuildContext context) {
    final entryLabel = isManga ? 'Chapters' : 'Episodes';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Synopsis', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 9),
        _ExpandableSynopsis(description: description),

        const SizedBox(height: 22),
        Text('Information', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        _InfoRow(
          icon: Icons.category_outlined,
          label: 'Type',
          value: isManga ? 'Manga' : 'Anime',
        ),
        if (status != null)
          _InfoRow(icon: Icons.info_outline, label: 'Status', value: status!),
        _InfoRow(
          icon: Icons.list_alt_rounded,
          label: entryLabel,
          value: entryCount.toString(),
        ),
        if (sourceName != null)
          _InfoRow(
            icon: Icons.extension_outlined,
            label: 'Source',
            value: sourceName!,
          ),
        if (sourceUrl != null)
          _InfoRow(
            icon: Icons.language_rounded,
            label: 'Website',
            value: Uri.tryParse(sourceUrl!)?.host ?? sourceUrl!,
          ),
        if (genres.isNotEmpty)
          _InfoRow(
            icon: Icons.local_offer_outlined,
            label: 'Genres',
            value: genres.join(', '),
          ),
      ],
    );
  }
}

class _ExpandableSynopsis extends StatefulWidget {
  const _ExpandableSynopsis({required this.description});

  final String? description;

  @override
  State<_ExpandableSynopsis> createState() => _ExpandableSynopsisState();
}

class _ExpandableSynopsisState extends State<_ExpandableSynopsis> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final description = widget.description?.trim() ?? '';
    if (description.isEmpty) {
      return Text(
        'No description is available for this title.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(height: 1.55, color: AppColors.overlay1),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: Text(
            description,
            maxLines: _expanded ? null : 4,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(height: 1.55, color: AppColors.subtext1),
          ),
        ),
        if (description.length > 220)
          TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(_expanded ? 'Show less' : 'Read more'),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.lavender),
        const SizedBox(width: 11),
        SizedBox(
          width: 76,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class DetailsEmptyPanel extends StatelessWidget {
  const DetailsEmptyPanel({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.mantle,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.surface0),
    ),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    ),
  );
}

class DetailsFailurePanel extends StatelessWidget {
  const DetailsFailurePanel({
    super.key,
    required this.message,
    this.onRetry,
  });
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Content details')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 38,
              color: AppColors.red,
            ),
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
    ),
  );
}
