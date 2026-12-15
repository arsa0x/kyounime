import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

/// Horizontal source picker shared by content sections and featured carousels.
class SourceSelector extends StatelessWidget {
  const SourceSelector({
    super.key,
    required this.sources,
    required this.selectedSourceId,
    required this.onSelect,
  });

  final List<rust.ExtensionInfo> sources;

  /// Null represents the "All Sources" selection.
  final String? selectedSourceId;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    if (sources.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: sources.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _SourceChip(
              label: 'All Sources',
              initial: '*',
              selected: selectedSourceId == null,
              onTap: () => onSelect(null),
            );
          }

          final source = sources[index - 1];
          final name = source.name.trim();
          final initial = name.isEmpty
              ? '?'
              : name.substring(0, 1).toUpperCase();

          return _SourceChip(
            label: name,
            initial: initial,
            selected: selectedSourceId == source.id,
            onTap: () => onSelect(source.id),
          );
        },
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.label,
    required this.initial,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String initial;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.mauve.withValues(alpha: 0.12)
          : AppColors.mantle,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.mauve : AppColors.surface0,
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.mauve : AppColors.surface0,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: TextStyle(
                    color: selected ? AppColors.crust : AppColors.subtext1,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.text : AppColors.subtext1,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.check_circle,
                  size: 13,
                  color: AppColors.mauve,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
