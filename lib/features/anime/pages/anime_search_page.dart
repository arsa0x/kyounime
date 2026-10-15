import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/providers/source_configuration_provider.dart';
import 'package:kyounime/widgets/compact_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AnimeSearchPage extends ConsumerStatefulWidget {
  const AnimeSearchPage({super.key});

  @override
  ConsumerState<AnimeSearchPage> createState() => _AnimeSearchPageState();
}

class _AnimeSearchPageState extends ConsumerState<AnimeSearchPage> {
  static const _debounceDuration = Duration(milliseconds: 450);

  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  Timer? _debounce;
  String _query = '';
  AnimeSourceKind? _selectedSource;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();

    // Rebuild so the clear button follows the text field content.
    setState(() {});

    _debounce = Timer(_debounceDuration, () {
      if (mounted) _submit(value);
    });
  }

  void _submit(String value) {
    _debounce?.cancel();

    final trimmed = value.trim();

    if (trimmed == _query) return;

    setState(() => _query = trimmed);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();

    setState(() => _query = '');

    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final sources = ref.watch(animeRepositoryProvider).getSearchSources();
    final preferredSource = ref.watch(preferredAnimeSourceProvider);

    final source = sources.isEmpty
        ? null
        : (sources.contains(_selectedSource)
              ? _selectedSource!
              : sources.contains(preferredSource)
              ? preferredSource
              : sources.first);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchBar(colors),
            if (source != null) _buildSourceChips(colors, sources, source),
            const Gap(12),
            Expanded(
              child: source == null
                  ? _buildMessage(
                      colors,
                      icon: LucideIcons.circleAlert,
                      title: 'No searchable source',
                      subtitle: 'None of the sources support search yet.',
                    )
                  : _buildBody(colors, source),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(ColorScheme colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 14, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => context.pop(),
            icon: const Icon(LucideIcons.chevronLeft, size: 22),
          ),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: _submit,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search anime...',
                hintStyle: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 14,
                ),
                isDense: true,
                filled: true,
                fillColor: colors.surfaceContainer,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                prefixIcon: Icon(
                  LucideIcons.search,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: _clear,
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceChips(
    ColorScheme colors,
    List<AnimeSourceKind> sources,
    AnimeSourceKind selected,
  ) {
    return SizedBox(
      height: 30,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: sources.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
          final source = sources[index];
          final isSelected = source == selected;

          return ChoiceChip(
            label: Text(
              source.name.capitalize(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
              ),
            ),
            selected: isSelected,
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            labelPadding: EdgeInsets.zero,
            visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
            backgroundColor: colors.surfaceContainer,
            selectedColor: colors.primaryContainer,
            side: BorderSide(
              color: isSelected ? colors.primary : colors.outlineVariant,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(7),
            ),
            onSelected: (value) {
              if (!value) return;

              setState(() => _selectedSource = source);
            },
          );
        },
      ),
    );
  }

  Widget _buildBody(ColorScheme colors, AnimeSourceKind source) {
    if (_query.isEmpty) {
      return _buildMessage(
        colors,
        icon: LucideIcons.search,
        title: 'Search ${source.name.capitalize()}',
        subtitle: 'Type an anime title to start searching.',
      );
    }

    final param = AnimeSearchParam(kind: source, query: _query);
    final asyncResult = ref.watch(searchAnimeProvider(param));

    return asyncResult.when(
      loading: () => _buildGrid(
        itemCount: 9,
        itemBuilder: (_, _) => const CompactCardSkeleton(),
      ),
      error: (error, stackTrace) {
        debugPrint('Search error: $source "$_query"\n$error');

        // Animein declares AnimeSearchContract but its search() still throws
        // UnimplementedError, so this is an expected state for now.
        if (error is UnimplementedError || error is UnsupportedError) {
          return _buildMessage(
            colors,
            icon: LucideIcons.circleAlert,
            title: 'Search not available yet',
            subtitle:
                '${source.name.capitalize()} does not support search yet.',
          );
        }

        return _buildMessage(
          colors,
          icon: Icons.cloud_off_outlined,
          title: 'Failed to search',
          subtitle: 'Check your connection and try again.',
          action: FilledButton.tonal(
            onPressed: () => ref.invalidate(searchAnimeProvider(param)),
            child: const Text('Retry'),
          ),
        );
      },
      data: (data) {
        final items = data.items;

        if (items.isEmpty) {
          return _buildMessage(
            colors,
            icon: Icons.search_off_rounded,
            title: 'No results',
            subtitle:
                'Nothing found for "$_query" in ${source.name.capitalize()}.',
          );
        }

        return _buildGrid(
          itemCount: items.length,
          itemBuilder: (_, index) => CompactCard(items[index]),
        );
      },
    );
  }

  Widget _buildGrid({
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
  }) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 130,
        childAspectRatio: 130 / 190,
        crossAxisSpacing: 9,
        mainAxisSpacing: 9,
      ),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    );
  }

  Widget _buildMessage(
    ColorScheme colors, {
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: colors.onSurfaceVariant),
            const Gap(12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Gap(6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            if (action != null) ...[const Gap(16), action],
          ],
        ),
      ),
    );
  }
}
