import 'package:flutter/material.dart';

/// Selectable chip for choosing an anime source. It uses the same style as the
/// source chips on the home sections.
class SourceChip extends StatelessWidget {
  const SourceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? colors.onPrimaryContainer : colors.onSurfaceVariant,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      labelPadding: EdgeInsets.zero,
      visualDensity: const VisualDensity(horizontal: -2, vertical: -1),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: colors.surfaceContainer,
      selectedColor: colors.primaryContainer,
      side: BorderSide(color: selected ? colors.primary : colors.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      onSelected: (value) {
        if (value) onSelected();
      },
    );
  }
}
