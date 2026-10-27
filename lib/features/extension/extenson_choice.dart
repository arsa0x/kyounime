import 'package:flutter/material.dart';
import 'package:signals/signals_flutter.dart';

enum ExtensionChoices { browse, local, installed }

final extensionChoice = Signal<ExtensionChoices>(ExtensionChoices.browse);

class ExtensionChoice extends StatelessWidget {
  const ExtensionChoice({super.key, required this.onChanged});

  final ValueChanged<ExtensionChoices>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SignalBuilder(
        builder: (context) {
          return Row(
            spacing: 8,
            children: [
              _buildChoice(
                context,
                ExtensionChoices.browse,
                'Browse',
                Icons.explore_outlined,
              ),
              _buildChoice(
                context,
                ExtensionChoices.local,
                'Local',
                Icons.folder_open_outlined,
              ),
              _buildChoice(
                context,
                ExtensionChoices.installed,
                'Installed',
                Icons.check_circle_outline,
              ),
            ].expand((widget) => [Expanded(child: widget)]).toList(),
          );
        },
      ),
    );
  }

  Widget _buildChoice(
    BuildContext context,
    ExtensionChoices choice,
    String label,
    IconData icon,
  ) {
    final colors = Theme.of(context).colorScheme;
    final selected = extensionChoice.value == choice;

    return InkWell(
      onTap: () {
        extensionChoice.value = choice;
        onChanged?.call(choice);
      },
      borderRadius: BorderRadius.circular(100),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainer,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            Icon(
              icon,
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
              size: 18,
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
