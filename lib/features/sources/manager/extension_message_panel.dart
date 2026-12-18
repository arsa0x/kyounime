import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class ExtensionMessagePanel extends StatelessWidget {
  const ExtensionMessagePanel({
    super.key,
    required this.icon,
    required this.message,
    this.isError = false,
  });

  final IconData icon;
  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: isError
                  ? Theme.of(context).colorScheme.error
                  : AppColors.mauve,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}

class BrokenExtensionTile extends StatelessWidget {
  const BrokenExtensionTile({
    super.key,
    required this.folder,
    required this.error,
    required this.onRepair,
  });

  final String folder;
  final String error;
  final VoidCallback onRepair;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(
          Icons.warning_amber_rounded,
          color: AppColors.peach,
        ),
        title: Text(folder),
        subtitle: const Text(
          'This extension could not be loaded. Check its files or reinstall it.',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'View technical details',
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Extension diagnostics'),
                  content: SingleChildScrollView(
                    child: SelectableText(error),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ],
                ),
              ),
              icon: const Icon(Icons.info_outline),
            ),
            IconButton(
              tooltip: 'Repair extension files',
              onPressed: onRepair,
              icon: const Icon(Icons.code),
            ),
          ],
        ),
      ),
    );
  }
}
