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
