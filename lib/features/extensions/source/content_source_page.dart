import 'dart:async';

import 'package:go_router/go_router.dart';

import 'package:kyounime/shared/theme/app_colors.dart';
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

  @override
  void initState() {
    super.initState();
    controller = ContentSourceController(extensionId: widget.extensionId);
    unawaited(controller.initialize());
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
      body: SignalBuilder(
        builder: (context) {
          final extension = controller.extension.value;
          final error = controller.error.value;
          if (extension == null && error == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (error != null && extension == null) {
            return _ErrorView(
              message: error.toString(),
              onRetry: controller.initialize,
            );
          }

          return Column(
            children: [
              if (controller.supportsSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: TextField(
                    onSubmitted: controller.search,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search this source',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: AppColors.mantle,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              if (controller.listingCapabilities.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final capability in controller.listingCapabilities)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _CapabilityChip(
                            label: _capabilityLabel(capability),
                            selected:
                                controller.selectedCapability.value ==
                                capability,
                            onTap: () => controller.selectCapability(capability),
                          ),
                        ),
                    ],
                  ),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    error.toString(),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: _ContentList(
                  controller: controller,
                  contentKind: widget.contentKind,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _capabilityLabel(rust.CapabilityKind capability) =>
      switch (capability) {
        rust.CapabilityKind.ongoing => 'Ongoing',
        rust.CapabilityKind.trending => 'Trending',
        _ => capability.name,
      };
}

class _CapabilityChip extends StatelessWidget {
  const _CapabilityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.mauve : AppColors.mantle,
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: selected ? AppColors.crust : AppColors.subtext0,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    ),
  );
}

class _ContentList extends StatelessWidget {
  const _ContentList({required this.controller, required this.contentKind});

  final ContentSourceController controller;
  final rust.ContentKind contentKind;

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final items = controller.items.value;
        if (controller.isLoading.value && items.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (items.isEmpty && controller.error.value == null) {
          return const Center(child: Text('No content found.'));
        }
        return RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length + (controller.hasNext.value ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == items.length) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Center(
                    child: FilledButton.tonal(
                      onPressed: controller.isLoadingMore.value
                          ? null
                          : controller.loadMore,
                      child: controller.isLoadingMore.value
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Load more'),
                    ),
                  ),
                );
              }
              final item = items[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => context.pushNamed(
                      'content-details',
                      pathParameters: {
                        'extensionId': controller.extensionId,
                        'contentId': item.id,
                      },
                      queryParameters: {'kind': contentKind.name},
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 64,
                              height: 84,
                              child: item.cover == null
                                  ? const ColoredBox(
                                      color: AppColors.surface0,
                                      child: Icon(
                                        Icons.image_outlined,
                                        color: AppColors.overlay1,
                                      ),
                                    )
                                  : Image.network(
                                      item.cover!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          const ColoredBox(
                                            color: AppColors.surface0,
                                            child: Icon(
                                              Icons.broken_image_outlined,
                                              color: AppColors.overlay1,
                                            ),
                                          ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  item.id,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: AppColors.subtext0),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.overlay1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 36),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}
