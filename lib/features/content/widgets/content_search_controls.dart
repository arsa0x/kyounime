import 'package:kyounime/features/content/controllers/content_search_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

/// Search input and source-specific filters for an Anime or Manga page.
class ContentSearchControls extends StatefulWidget {
  const ContentSearchControls({super.key, required this.controller});

  final ContentSearchController controller;

  @override
  State<ContentSearchControls> createState() => _ContentSearchControlsState();
}

class _ContentSearchControlsState extends State<ContentSearchControls> {
  late final TextEditingController _queryController;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(
      text: widget.controller.query.value,
    );
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final controller = widget.controller;
        final sources = controller.sources.value;
        if (sources.isEmpty) return const SizedBox.shrink();

        final selectedSourceId = controller.selectedSourceId.value;
        final selectedSource = sources
            .where((source) => source.id == selectedSourceId)
            .firstOrNull;
        final genres = controller.genres.value;
        final selectedGenreId = controller.selectedGenreId.value;
        final hasCriteria =
            controller.query.value.isNotEmpty ||
            selectedGenreId != null ||
            controller.isSearchActive.value;
        final canSearch =
            selectedSourceId != null &&
            ((controller.supportsTextSearch &&
                    controller.query.value.trim().isNotEmpty) ||
                (controller.supportsGenreSearch && selectedGenreId != null));

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  PopupMenuButton<String>(
                    tooltip: 'Select source',
                    onSelected: (value) {
                      _queryController.clear();
                      controller.selectSource(value);
                    },
                    itemBuilder: (context) => [
                      for (final source in sources)
                        PopupMenuItem(
                          value: source.id,
                          child: Row(
                            children: [
                              Expanded(child: Text(source.name)),
                              if (source.id == selectedSourceId)
                                const Icon(Icons.check, size: 18),
                            ],
                          ),
                        ),
                    ],
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 132),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              selectedSource?.name ?? 'Source',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_drop_down, size: 20),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      enabled: controller.supportsTextSearch,
                      controller: _queryController,
                      textInputAction: TextInputAction.search,
                      onChanged: controller.updateQuery,
                      onSubmitted: (_) => controller.submit(),
                      decoration: InputDecoration(
                        hintText: controller.supportsTextSearch
                            ? 'Search ${controller.contentKind.name}...'
                            : 'Keyword search unavailable',
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Search',
                    onPressed: canSearch ? controller.submit : null,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ],
              ),
              if (controller.supportsGenreSearch && genres.isNotEmpty)
                DropdownButton<String>(
                  isExpanded: true,
                  value: selectedGenreId,
                  hint: const Text('Search by genre'),
                  items: [
                    for (final genre in genres)
                      DropdownMenuItem(
                        value: genre.id,
                        child: Text(genre.name),
                      ),
                  ],
                  onChanged: (value) {
                    _queryController.clear();
                    controller.selectGenre(value);
                  },
                ),
              if (hasCriteria)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      _queryController.clear();
                      controller.clear();
                    },
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Clear search'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
