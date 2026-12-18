import 'package:kyounime/shared/widgets/extension_icon.dart';
import 'extension_repository.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';

/// One catalog entry with its install, update or incompatible state.
class ExtensionCatalogTile extends StatelessWidget {
  const ExtensionCatalogTile({
    super.key,
    required this.entry,
    required this.isInstalling,
    required this.isBusy,
    required this.onInstall,
    this.repositoryName,
    this.repositoryCount = 1,
    this.availableRepositories = const [],
    this.selectedRepositoryUrl,
    this.onRepositoryChanged,
  });

  final rust.CatalogExtension entry;
  final bool isInstalling;
  final bool isBusy;
  final VoidCallback onInstall;
  final String? repositoryName;
  final int repositoryCount;
  final List<ExtensionRepository> availableRepositories;
  final String? selectedRepositoryUrl;
  final ValueChanged<String?>? onRepositoryChanged;

  @override
  Widget build(BuildContext context) {
    final installed = entry.installedVersion;
    final kinds = entry.contentKinds.map((kind) => kind.name).join(' · ');

    final String? status = !entry.compatible
        ? 'Needs a newer version of the app'
        : entry.updateAvailable
        ? 'Installed v$installed, update available'
        : installed != null
        ? 'Installed'
        : null;

    final String? label = !entry.compatible
        ? null
        : entry.updateAvailable
        ? 'Update'
        : installed == null
        ? 'Install'
        : null;

    return Card(
      child: ListTile(
        leading: ExtensionIcon(
          extensionId: entry.id,
          remoteUrl: entry.icon,
          size: 48,
        ),
        title: Text(entry.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('v${entry.version} · $kinds'),
            if (repositoryName != null)
              Text(repositoryCount > 1
                  ? 'Available in $repositoryCount repositories'
                  : 'From $repositoryName'),
            if (repositoryCount > 1 && onRepositoryChanged != null)
              DropdownButton<String>(
                isExpanded: true,
                value: selectedRepositoryUrl,
                isDense: true,
                underline: const SizedBox.shrink(),
                items: [
                  for (final repository in availableRepositories)
                    DropdownMenuItem(
                      value: repository.url,
                      child: Text(repository.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: onRepositoryChanged,
              ),
            if (entry.description.isNotEmpty) Text(entry.description),
            if (status != null)
              Text(
                status,
                style: TextStyle(
                  color: entry.compatible
                      ? null
                      : Theme.of(context).colorScheme.error,
                ),
              ),
          ],
        ),
        isThreeLine: true,
        trailing: isInstalling
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : label == null
            ? null
            : FilledButton(
                onPressed: isBusy ? null : onInstall,
                child: Text(label),
              ),
      ),
    );
  }
}
