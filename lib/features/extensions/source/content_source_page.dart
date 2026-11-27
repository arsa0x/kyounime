import 'dart:async';

import 'package:go_router/go_router.dart';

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
                    decoration: const InputDecoration(
                      hintText: 'Search this source',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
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
                          child: ChoiceChip(
                            label: Text(_capabilityLabel(capability)),
                            selected:
                                controller.selectedCapability.value ==
                                capability,
                            onSelected: (_) =>
                                controller.selectCapability(capability),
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
                    child: OutlinedButton(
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
              return Card(
                child: ListTile(
                  leading: item.cover == null
                      ? const SizedBox(
                          width: 48,
                          child: Icon(Icons.image_outlined),
                        )
                      : SizedBox(
                          width: 48,
                          child: Image.network(
                            item.cover!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                  title: Text(item.title),
                  subtitle: Text(item.id),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.pushNamed(
                    'content-details',
                    pathParameters: {
                      'extensionId': controller.extensionId,
                      'contentId': item.id,
                    },
                    queryParameters: {'kind': contentKind.name},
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
