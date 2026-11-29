import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/features/extensions/manager/extension_explore_card.dart';
import 'package:kyounime/features/extensions/manager/extension_installed_tile.dart';
import 'package:kyounime/features/extensions/manager/extension_message_panel.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'extension_controller.dart';

class ExtensionPage extends StatefulWidget {
  const ExtensionPage({super.key});

  @override
  State<ExtensionPage> createState() => _ExtensionPageState();
}

enum _ExtensionMenuAction { installZip, rescan }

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

  Future<void> _rescanExtensions() async {
    await controller.rescan();
    if (!mounted) return;

    final message =
        controller.error.value?.toString() ??
        controller.notice.value ??
        'Extension registry refreshed.';
    _showMessage(message);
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

  void _handleMenuAction(_ExtensionMenuAction action) {
    switch (action) {
      case _ExtensionMenuAction.installZip:
        unawaited(_installExtension());
        break;
      case _ExtensionMenuAction.rescan:
        unawaited(_rescanExtensions());
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Extensions'),
        actions: [
          IconButton(
            tooltip: 'Refresh extensions',
            onPressed: controller.refresh,
            icon: const Icon(Icons.refresh),
          ),
          PopupMenuButton<_ExtensionMenuAction>(
            tooltip: 'More options',
            onSelected: _handleMenuAction,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _ExtensionMenuAction.installZip,
                child: Text('Install from ZIP'),
              ),
              PopupMenuItem(
                value: _ExtensionMenuAction.rescan,
                child: Text('Rescan extension directory'),
              ),
            ],
          ),
        ],
      ),
      body: SignalBuilder(
        builder: (context) {
          final isLoading = controller.isLoading.value;
          final isInstalling = controller.isInstalling.value;
          final installed = controller.extensions.value;
          final broken = controller.brokenExtensions.value;
          final error = controller.error.value;

          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                ExtensionExploreCard(onExplore: _openCatalog),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Installed Extensions',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Text(
                      '${installed.length}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (error != null) ...[
                  ExtensionMessagePanel(
                    icon: Icons.error_outline,
                    message: error.toString(),
                    isError: true,
                  ),
                  const SizedBox(height: 12),
                ],
                if (isLoading && installed.isEmpty && broken.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (installed.isEmpty)
                  const ExtensionMessagePanel(
                    icon: Icons.extension_outlined,
                    message:
                        'No extensions installed yet. Explore the catalog or install a ZIP package to add a source.',
                  )
                else
                  for (final extension in installed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ExtensionInstalledTile(
                        extension: extension,
                        isUninstalling:
                            controller.uninstallingExtensionId.value ==
                            extension.id,
                        onEdit: () => context.pushNamed(
                          'extension-editor',
                          pathParameters: {'extensionId': extension.id},
                        ),
                        onUninstall: () => _uninstallExtension(
                          extension.id,
                          extension.name,
                        ),
                      ),
                    ),
                if (isInstalling)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: LinearProgressIndicator(),
                  ),
                if (broken.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(
                    'Needs Attention',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  for (final item in broken)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: BrokenExtensionTile(
                        folder: item.folder,
                        error: item.error,
                        onRepair: () => context.pushNamed(
                          'extension-editor',
                          pathParameters: {'extensionId': item.folder},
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
