import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/features/extensions/manager/extension_explore_card.dart';
import 'package:kyounime/features/extensions/manager/extension_installed_tile.dart';
import 'package:kyounime/features/extensions/manager/extension_message_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:signals/signals_flutter.dart';

import 'extension_controller.dart';

class ExtensionPage extends StatefulWidget {
  const ExtensionPage({super.key});

  @override
  State<ExtensionPage> createState() => _ExtensionPageState();
}

enum _ExtensionMenuAction { installZip, rescan }
enum _ExtensionFilter { all, anime, manga }

class _ExtensionPageState extends State<ExtensionPage> {
  late final ExtensionManagerController controller;
  _ExtensionFilter _filter = _ExtensionFilter.all;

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

  void _openExtensionSource(rust.ExtensionInfo extension) {
    final rust.ContentKind? kind =
        extension.contentKinds.contains(rust.ContentKind.anime)
        ? rust.ContentKind.anime
        : extension.contentKinds.contains(rust.ContentKind.manga)
        ? rust.ContentKind.manga
        : null;

    if (kind == null) {
      _showMessage('This extension does not declare a supported content type.');
      return;
    }

    context.pushNamed(
      'content-source',
      pathParameters: {'extensionId': extension.id},
      queryParameters: {'kind': kind.name},
    );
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
          final animeCount = installed
              .where((item) => item.contentKinds.contains(rust.ContentKind.anime))
              .length;
          final mangaCount = installed
              .where((item) => item.contentKinds.contains(rust.ContentKind.manga))
              .length;
          final filtered = installed.where((item) {
            return switch (_filter) {
              _ExtensionFilter.all => true,
              _ExtensionFilter.anime =>
                item.contentKinds.contains(rust.ContentKind.anime),
              _ExtensionFilter.manga =>
                item.contentKinds.contains(rust.ContentKind.manga),
            };
          }).toList();

          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                ExtensionExploreCard(
                  onExplore: _openCatalog,
                  onInstall: _installExtension,
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    Expanded(
                      child: _ExtensionStat(
                        icon: Icons.extension_rounded,
                        label: 'Installed',
                        value: installed.length.toString(),
                        accent: const Color(0xFFCBA6F7),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ExtensionStat(
                        icon: Icons.movie_outlined,
                        label: 'Anime',
                        value: animeCount.toString(),
                        accent: const Color(0xFF89B4FA),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ExtensionStat(
                        icon: Icons.menu_book_rounded,
                        label: 'Manga',
                        value: mangaCount.toString(),
                        accent: const Color(0xFFF5C2E7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your library',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Manage the sources connected to KyouNime.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: const Color(0xFFA6ADC8)),
                          ),
                        ],
                      ),
                    ),
                    if (installed.isNotEmpty)
                      Text(
                        '${installed.length} SOURCES',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: const Color(0xFFA6ADC8),
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  children: [
                    _filterChip('All', _ExtensionFilter.all, installed.length),
                    _filterChip('Anime', _ExtensionFilter.anime, animeCount),
                    _filterChip('Manga', _ExtensionFilter.manga, mangaCount),
                  ],
                ),
                const SizedBox(height: 14),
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
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (installed.isEmpty)
                  const ExtensionMessagePanel(
                    icon: Icons.extension_outlined,
                    message: 'No extensions installed yet. Explore the catalog or install a ZIP package to add your first source.',
                  )
                else if (filtered.isEmpty)
                  ExtensionMessagePanel(
                    icon: _filter == _ExtensionFilter.anime
                        ? Icons.movie_outlined
                        : Icons.menu_book_outlined,
                    message: 'No ${_filter.name} extensions installed. Try another filter or explore the catalog.',
                  )
                else
                  for (final extension in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ExtensionInstalledTile(
                        extension: extension,
                        isUninstalling:
                            controller.uninstallingExtensionId.value ==
                            extension.id,
                        onOpen: () => _openExtensionSource(extension),
                        onEdit: () => context.pushNamed(
                          'extension-editor',
                          pathParameters: {'extensionId': extension.id},
                        ),
                        onUninstall: () =>
                            _uninstallExtension(extension.id, extension.name),
                      ),
                    ),
                if (isInstalling) ...[
                  const SizedBox(height: 4),
                  const LinearProgressIndicator(),
                ],
                if (broken.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Needs attention',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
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

  Widget _filterChip(String label, _ExtensionFilter value, int count) {
    final selected = _filter == value;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => setState(() => _filter = value),
      label: Text('$label  $count'),
      showCheckmark: false,
      selectedColor: const Color(0xFFCBA6F7).withValues(alpha: 0.18),
      side: BorderSide(
        color: selected
            ? const Color(0xFFCBA6F7)
            : const Color(0xFF45475A),
      ),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFFCBA6F7) : null,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

class _ExtensionStat extends StatelessWidget {
  const _ExtensionStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF181825),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF313244)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 19),
          const SizedBox(height: 12),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: const Color(0xFFA6ADC8),
            ),
          ),
        ],
      ),
    );
  }
}
