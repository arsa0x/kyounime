import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

class ContentFilterChip extends StatelessWidget {
  const ContentFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.mauve : AppColors.mantle,
    borderRadius: BorderRadius.circular(30),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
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

class ContentSourceSelector extends StatelessWidget {
  const ContentSourceSelector({
    required this.sources,
    required this.selectedId,
    required this.onChanged,
    super.key,
  });

  final List<rust.ExtensionInfo> sources;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const ContentSectionHeading(title: 'By Source', trailing: 'Installed'),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ContentFilterChip(
              label: 'All',
              selected: selectedId == null,
              onTap: () => onChanged(null),
            ),
            for (final source in sources) ...[
              const SizedBox(width: 8),
              ContentFilterChip(
                label: source.name,
                selected: selectedId == source.id,
                onTap: () => onChanged(source.id),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}

class ContentSectionHeading extends StatelessWidget {
  const ContentSectionHeading({required this.title, this.trailing, super.key});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const Spacer(),
      if (trailing != null)
        Text(
          trailing!,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: AppColors.overlay1),
        ),
    ],
  );
}

class ContentEmptyState extends StatelessWidget {
  const ContentEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 18),
    child: Column(
      children: [
        Icon(icon, size: 36, color: AppColors.overlay1),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.subtext0),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 12),
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}
