import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

class ExtensionInstalledTile extends StatelessWidget {
  const ExtensionInstalledTile({
    super.key,
    required this.extension,
    required this.isUninstalling,
    required this.onOpen,
    required this.onEdit,
    required this.onUninstall,
  });

  final rust.ExtensionInfo extension;
  final bool isUninstalling;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final kinds = extension.contentKinds;
    final contentKinds = kinds.map((kind) => kind.name).join('  ·  ');
    final kindIcon = kinds.contains(rust.ContentKind.anime)
        ? Icons.movie_outlined
        : Icons.menu_book_outlined;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.surface0,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.extension_rounded,
                  color: AppColors.mauve,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      extension.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${contentKinds.isEmpty ? 'Extension' : contentKinds} · v${extension.version}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.surface0,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 7, color: AppColors.green),
                    const SizedBox(width: 5),
                    Text(
                      'Installed',
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: AppColors.green),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Extension actions',
                enabled: !isUninstalling,
                onSelected: (action) {
                  if (action == 'edit') onEdit();
                  if (action == 'uninstall') onUninstall();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit extension')),
                  PopupMenuItem(value: 'uninstall', child: Text('Uninstall')),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: isUninstalling
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.more_vert, color: AppColors.subtext0),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
