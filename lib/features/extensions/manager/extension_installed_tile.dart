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
      color: AppColors.mantle,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.surface0),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.mauve.withValues(alpha: 0.22),
                      AppColors.surface0,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(kindIcon, color: AppColors.mauve, size: 23),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      extension.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            contentKinds.isEmpty ? 'Extension' : contentKinds,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.subtext0),
                          ),
                        ),
                        Text(
                          '  ·  v${extension.version}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.overlay1),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.circle, size: 6, color: AppColors.green),
                    const SizedBox(width: 5),
                    Text(
                      'Ready',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.green,
                        fontWeight: FontWeight.w700,
                      ),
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
