import 'dart:async';

import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'extension_catalog_controller.dart';
import 'extension_catalog_tile.dart';

/// Browse the online catalog and install or update extensions.
///
/// Pops with `true` when something was installed or updated.
class ExtensionCatalogPage extends StatefulWidget {
  const ExtensionCatalogPage({super.key});

  @override
  State<ExtensionCatalogPage> createState() => _ExtensionCatalogPageState();
}

class _ExtensionCatalogPageState extends State<ExtensionCatalogPage> {
  late final ExtensionCatalogController controller;

  @override
  void initState() {
    super.initState();
    controller = ExtensionCatalogController();
    unawaited(controller.load());
  }

  Future<void> _manageRepositories() async {
    final nameController = TextEditingController();
    final urlController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Catalog repositories'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final repository in controller.repositories.value)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(repository.name),
                      subtitle: Text(repository.url),
                      trailing: repository.url == controller.repositories.value.first.url
                          ? const Icon(Icons.lock_outline, size: 18)
                          : IconButton(
                              tooltip: 'Remove repository',
                              onPressed: () async {
                                await controller.removeRepository(repository.url);
                                setDialogState(() {});
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                    ),
                  const Divider(),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Repository name'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: urlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Catalog URL (HTTPS)',
                      hintText: 'https://example.com/catalog.json',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                await controller.addRepository(
                  name: nameController.text,
                  url: urlController.text,
                );
                if (controller.error.value == null) {
                  nameController.clear();
                  urlController.clear();
                }
                setDialogState(() {});
              },
              child: const Text('Add repository'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    urlController.dispose();
    if (!mounted) return;
    final message = controller.error.value?.toString() ?? controller.notice.value;
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _install(rust.CatalogExtension entry) async {
    await controller.install(entry);
    if (!mounted) return;

    final message =
        controller.error.value?.toString() ?? controller.notice.value;
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(controller.changedInstalled);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Extension catalog'),
          actions: [
            IconButton(
              tooltip: 'Manage repositories',
              onPressed: _manageRepositories,
              icon: const Icon(Icons.storage_outlined),
            ),
            IconButton(
              tooltip: 'Reload catalog',
              onPressed: controller.load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SignalBuilder(
          builder: (context) {
            final items = controller.extensions.value;
            final error = controller.error.value;

            if (controller.isLoading.value && items.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }

            return RefreshIndicator(
              onRefresh: controller.load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (error != null)
                    Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.error_outline,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: Text(error.toString()),
                      ),
                    ),
                  if (items.isEmpty && error == null)
                    const Card(
                      child: ListTile(
                        leading: Icon(Icons.extension_off_outlined),
                        title: Text('The catalog has no extensions.'),
                      ),
                    ),
                  for (final entry in items)
                    ExtensionCatalogTile(
                      entry: entry,
                      isInstalling: controller.installingId.value == entry.id,
                      isBusy: controller.installingId.value != null,
                      repositoryName: controller.repositoryNameFor(entry.id),
                      repositoryCount: controller.repositoryCountFor(entry.id),
                      availableRepositories: controller.repositoriesFor(entry.id),
                      selectedRepositoryUrl: controller.repositoryUrlFor(entry.id),
                      onRepositoryChanged: (url) {
                        if (url != null) controller.selectRepository(entry.id, url);
                      },
                      onInstall: () => _install(entry),
                    ),
                  if (controller.skipped.value > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '${controller.skipped.value} catalog entries were '
                        'ignored (invalid or need a newer app).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
