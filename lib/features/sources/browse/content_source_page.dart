import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/content_failure.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/shared/widgets/compact_card.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'content_source_controller.dart';

class ContentSourcePage extends StatefulWidget {
  const ContentSourcePage({
    required this.extensionId,
    required this.contentKind,
    super.key,
  });

  final String extensionId;
  final rust.ContentKind contentKind;

  @override
  State<ContentSourcePage> createState() => _ContentSourcePageState();
}

class _ContentSourcePageState extends State<ContentSourcePage> {
  late final ContentSourceController controller;
  late final TextEditingController _queryController;

  @override
  void initState() {
    super.initState();
    controller = ContentSourceController(
      extensionId: widget.extensionId,
      contentKind: widget.contentKind,
    );
    _queryController = TextEditingController();
    unawaited(controller.initialize());
  }

  @override
  void dispose() {
    _queryController.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: SignalBuilder(
          builder: (context) =>
              Text(controller.extension.value?.name ?? 'Source'),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            spacing: 18,
            children: [
              _SearchField(
                controller: controller,
                queryController: _queryController,
              ),
              SignalBuilder(
                builder: (context) {
                  if (controller.error.value != null &&
                      (controller.extension.value == null ||
                          controller.selectedCapability.value == null)) {
                    final failure = controller.error.value;
                    return _ErrorView(
                      message: failure.toString(),
                      onRetry: failure is ContentFailure && !failure.retryable
                          ? null
                          : controller.initialize,
                    );
                  }

                  if (controller.extension.value == null) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  return Column(
                    spacing: 18,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _CapabilitySelector(
                        controller: controller,
                        queryController: _queryController,
                      ),
                      _ContentResults(
                        controller: controller,
                        contentKind: widget.contentKind,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.queryController});

  final ContentSourceController controller;
  final TextEditingController queryController;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final hasQuery = controller.query.value.isNotEmpty;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  enabled: controller.supportsSearch,
                  controller: queryController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: controller.search,
                  decoration: InputDecoration(
                    hintText: controller.supportsSearch
                        ? 'Search ${controller.extension.value?.name ?? 'source'}...'
                        : 'Search unavailable for this source',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: hasQuery
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              queryController.clear();
                              controller.search('');
                            },
                            icon: const Icon(Icons.close),
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.mantle,
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Search',
                onPressed: controller.supportsSearch
                    ? () => controller.search(queryController.text)
                    : null,
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CapabilitySelector extends StatelessWidget {
  const _CapabilitySelector({
    required this.controller,
    required this.queryController,
  });

  final ContentSourceController controller;
  final TextEditingController queryController;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final capabilities = controller.listingCapabilities;
        if (capabilities.isEmpty) return const SizedBox.shrink();

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.mantle,
              border: Border.all(color: AppColors.surface0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                spacing: 4,
                children: [
                  for (final capability in capabilities)
                    _CapabilityTab(
                      label: _capabilityLabel(capability),
                      icon: _capabilityIcon(capability),
                      selected:
                          controller.selectedCapability.value == capability,
                      onTap: () {
                        queryController.clear();
                        controller.selectCapability(capability);
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _capabilityIcon(rust.CapabilityKind capability) =>
      switch (capability) {
        rust.CapabilityKind.ongoing => Icons.play_circle_outline_rounded,
        rust.CapabilityKind.trending => Icons.trending_up_rounded,
        rust.CapabilityKind.complete => Icons.check_circle_outline_rounded,
        rust.CapabilityKind.upcoming => Icons.event_available_outlined,
        _ => Icons.category_outlined,
      };

  String _capabilityLabel(rust.CapabilityKind capability) =>
      switch (capability) {
        rust.CapabilityKind.ongoing => 'Ongoing',
        rust.CapabilityKind.trending => 'Trending',
        rust.CapabilityKind.complete => 'Complete',
        rust.CapabilityKind.upcoming => 'Upcoming',
        _ => capability.name,
      };
}

class _CapabilityTab extends StatelessWidget {
  const _CapabilityTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.text : AppColors.subtext0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? AppColors.surface0 : Colors.transparent,
        border: Border.all(
          color: selected ? AppColors.surface1 : Colors.transparent,
        ),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: selected ? AppColors.mauve : AppColors.overlay1,
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContentResults extends StatelessWidget {
  const _ContentResults({required this.controller, required this.contentKind});

  final ContentSourceController controller;
  final rust.ContentKind contentKind;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final items = controller.items.value;
        final isSearching =
            controller.selectedCapability.value == rust.CapabilityKind.search &&
            controller.query.value.isNotEmpty;
        final isSearchIdle =
            controller.selectedCapability.value == rust.CapabilityKind.search &&
            controller.query.value.isEmpty;
        final title = isSearching
            ? 'Search results'
            : isSearchIdle
            ? ''
            : _capabilityLabel(controller.selectedCapability.value);

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              if (title.isNotEmpty)
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              if (controller.isLoading.value && items.isEmpty)
                _LoadingGrid()
              else if (items.isEmpty && controller.error.value != null)
                ContentEmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Unable to load content',
                  message: controller.error.value is ContentFailure
                      ? (controller.error.value! as ContentFailure).message
                      : 'Unable to load content from this source.',
                  actionLabel:
                      controller.error.value is ContentFailure &&
                          !(controller.error.value! as ContentFailure).retryable
                      ? null
                      : 'Try again',
                  onAction:
                      controller.error.value is ContentFailure &&
                          !(controller.error.value! as ContentFailure).retryable
                      ? null
                      : controller.refresh,
                )
              else if (isSearchIdle)
                const ContentEmptyState(
                  icon: Icons.search_rounded,
                  title: 'Search this source',
                  message:
                      'Enter a keyword above to find content from this source.',
                )
              else if (items.isEmpty)
                ContentEmptyState(
                  icon: Icons.movie_filter_outlined,
                  title: isSearching
                      ? 'No results found'
                      : 'No content available',
                  message: isSearching
                      ? 'Try another keyword.'
                      : 'This source has no content in this section right now.',
                  actionLabel: 'Retry',
                  onAction: controller.refresh,
                )
              else ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.maxWidth / 142)
                        .floor()
                        .clamp(2, 6)
                        .toInt();
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 10,
                        childAspectRatio: 130 / 190,
                      ),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return CompactCard(
                          content: item,
                          extensionId: controller.extensionId,
                          onTap: () => context.pushNamed(
                            'content-details',
                            pathParameters: {
                              'extensionId': controller.extensionId,
                              'contentId': item.id,
                            },
                            queryParameters: {'kind': contentKind.name},
                          ),
                        );
                      },
                    );
                  },
                ),
                if (controller.hasNext.value ||
                    controller.isLoadingMore.value ||
                    controller.error.value != null)
                  Center(
                    child: OutlinedButton.icon(
                      onPressed: controller.isLoadingMore.value
                          ? null
                          : controller.loadMore,
                      icon: controller.isLoadingMore.value
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.expand_more),
                      label: Text(
                        controller.isLoadingMore.value
                            ? 'Loading...'
                            : controller.error.value == null
                            ? 'Load more'
                            : 'Retry',
                      ),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _capabilityLabel(rust.CapabilityKind? capability) {
    if (capability == null) return '';
    return switch (capability) {
      rust.CapabilityKind.ongoing => 'Ongoing',
      rust.CapabilityKind.trending => 'Trending',
      rust.CapabilityKind.complete => 'Complete',
      rust.CapabilityKind.upcoming => 'Upcoming',
      rust.CapabilityKind.search => 'Search results',
      _ => capability.name,
    };
  }
}

class _LoadingGrid extends StatelessWidget {
  const _LoadingGrid();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / 142)
            .floor()
            .clamp(2, 6)
            .toInt();
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: columns * 2,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 10,
            childAspectRatio: 130 / 190,
          ),
          itemBuilder: (context, index) => const CompactCardSkeleton(),
        );
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ContentEmptyState(
    icon: Icons.extension_off_outlined,
    title: 'Unable to open source',
    message: message,
    actionLabel: onRetry == null ? null : 'Retry',
    onAction: onRetry,
  );
}
