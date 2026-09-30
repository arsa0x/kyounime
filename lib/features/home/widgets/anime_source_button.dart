import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/content/domain/models/source_kind.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime/providers/anime_source_provider.dart';
import 'package:kyounime/storage/preferences/anime_source_preference.dart';

Widget animeSourceButtons(
  WidgetRef ref, {
  required HomeSectionCategory category,
  required List<AnimeSourceKind> sources,
  required AnimeSourceKind selectedSource,
}) {
  final colors = Theme.of(ref.context).colorScheme;

  return SizedBox(
    height: 30,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: sources.length,
      separatorBuilder: (_, _) => const SizedBox(width: 7),
      itemBuilder: (context, index) {
        final source = sources[index];
        final selected = source == selectedSource;

        return ChoiceChip(
          label: Text(
            source.name.capitalize(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected
                  ? colors.onPrimaryContainer
                  : colors.onSurfaceVariant,
            ),
          ),
          selected: selected,
          showCheckmark: false,

          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 0),
          labelPadding: EdgeInsets.zero,

          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),

          backgroundColor: colors.surfaceContainer,
          selectedColor: colors.primaryContainer,

          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
            width: 1,
          ),

          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),

          onSelected: (value) {
            if (!value) return;

            ref
                .read(animeSourceStateProvider.notifier)
                .setSource(category, source);
          },
        );
      },
    ),
  );
}
