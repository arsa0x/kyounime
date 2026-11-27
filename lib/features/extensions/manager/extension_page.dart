import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'extension_controller.dart';

class ExtensionPage extends StatefulWidget {
  const ExtensionPage({super.key});

  @override
  State<ExtensionPage> createState() => _ExtensionPageState();
}

class _ExtensionPageState extends State<ExtensionPage> {
  late final ExtensionManagerController controller;

  @override
  void initState() {
    super.initState();
    controller = ExtensionManagerController();
    unawaited(controller.refresh());
  }

  Future<void> _installExtension() async {
    final result = await controller.installFromFile();
    if (!mounted) return;

    final message = controller.notice.value;
    if (result != null && message != null) {
      _showMessage(message);
    } else if (controller.error.value case final error?) {
      _showMessage(error.toString());
    }
  }

  Future<void> _openCatalog() async {
    final changed = await context.pushNamed<bool>('extension-catalog');
    if (changed == true) await controller.refresh();
  }

  Future<void> _uninstallExtension(String id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Uninstall extension?'),
        content: Text('Remove $name from this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Uninstall'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await controller.uninstall(id);
    if (!mounted) return;

    final error = controller.error.value;
    _showMessage(error?.toString() ?? controller.notice.value ?? 'Done.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Extensions'),
        actions: [
          IconButton(
            tooltip: 'Browse catalog',
            onPressed: _openCatalog,
            icon: const Icon(Icons.cloud_download_outlined),
          ),
          IconButton(
            tooltip: 'Rescan extension directory',
            onPressed: controller.rescan,
            icon: const Icon(Icons.sync),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: controller.refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: SignalBuilder(
        builder: (context) => FloatingActionButton.extended(
          onPressed: controller.isInstalling.value ? null : _installExtension,
          icon: controller.isInstalling.value
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add),
          label: Text(
            controller.isInstalling.value ? 'Installing' : 'Install ZIP',
          ),
        ),
      ),
      body: SignalBuilder(
        builder: (context) {
          final isLoading = controller.isLoading.value;
          final installed = controller.extensions.value;
          final broken = controller.brokenExtensions.value;
          final error = controller.error.value;

          if (isLoading && installed.isEmpty && broken.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (error != null) ...[
                  _MessagePanel(
                    icon: Icons.error_outline,
                    message: error.toString(),
                    isError: true,
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Installed (${installed.length})',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (installed.isEmpty)
                  const _MessagePanel(
                    icon: Icons.extension_outlined,
                    message: 'No extensions installed yet. Install a .zip package to add a source.',
                  )
                else
                  for (final extension in installed)
                    _ExtensionTile(
                      extension: extension,
                      isUninstalling:
                          controller.uninstallingExtensionId.value ==
                          extension.id,
                      onUninstall: () =>
                          _uninstallExtension(extension.id, extension.name),
                      onEdit: () => context.pushNamed(
                        'extension-editor',
                        pathParameters: {'extensionId': extension.id},
                      ),
                    ),
                if (broken.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Could not load (${broken.length})',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  for (final item in broken)
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.orange,
                        ),
                        title: Text(item.folder),
                        subtitle: Text(item.error),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: 'Repair extension files',
                          onPressed: () => context.pushNamed(
                            'extension-editor',
                            pathParameters: {'extensionId': item.folder},
                          ),
                          icon: const Icon(Icons.code),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ExtensionTile extends StatelessWidget {
  const _ExtensionTile({
    required this.extension,
    required this.isUninstalling,
    required this.onUninstall,
    required this.onEdit,
  });

  final rust.ExtensionInfo extension;
  final bool isUninstalling;
  final VoidCallback onUninstall;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final contentKinds = extension.contentKinds
        .map((kind) => kind.name)
        .join(' · ');
    final capabilities = extension.capabilities
        .map((capability) => capability.name)
        .join(', ');

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.extension_outlined)),
          title: Text(extension.name),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('v${extension.version} · $contentKinds'),
              const SizedBox(height: 4),
              Text(capabilities),
            ],
          ),
          isThreeLine: true,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Edit extension files',
                onPressed: onEdit,
                icon: const Icon(Icons.code),
              ),
              IconButton(
                tooltip: 'Uninstall',
                onPressed: isUninstalling ? null : onUninstall,
                icon: isUninstalling
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({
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
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: isError ? Theme.of(context).colorScheme.error : null,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}
