import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:kyounime/app/locator.dart';
import 'package:kyounime/features/plugin_source_page.dart';
import 'package:kyounime/plugins/models.dart';
import 'package:kyounime/plugins/plugin_manager.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _manager = locator<PluginManager>();
  late Future<List<InstalledPlugin>> _plugins = _manager.discoverPlugins();
  bool _busy = false;

  void _reload() {
    if (!mounted) return;
    setState(() => _plugins = _manager.discoverPlugins());
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? const Color(0xFF8D3D55) : null,
        ),
      );
  }

  Future<void> _installZip() async {
    if (_busy) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
      withData: true,
    );
    if (result == null || !mounted) return;
    final bytes = result.files.single.bytes;
    if (bytes == null) {
      _showMessage('Could not read the selected ZIP file.', isError: true);
      return;
    }

    setState(() => _busy = true);
    try {
      final package = _manager.inspectArchive(bytes);
      final alreadyInstalled = await _manager.isInstalled(package.manifest.id);
      var overwrite = false;

      if (alreadyInstalled) {
        if (!mounted) return;
        overwrite = await showDialog<bool>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Replace installed plugin?'),
                content: Text(
                  '${package.manifest.name} (v${package.manifest.version}) '
                  'is already installed. Replace the existing version?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Replace'),
                  ),
                ],
              ),
            ) ??
            false;
        if (!overwrite) return;
      }

      final manifest = await _manager.installPackage(
        package,
        overwrite: overwrite,
      );
      _showMessage('Installed ${manifest.name} v${manifest.version}.');
    } on PluginException catch (e) {
      _showMessage(e.message, isError: true);
    } catch (e) {
      _showMessage('Could not install plugin: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
      _reload();
    }
  }

  Future<void> _uninstall(InstalledPlugin plugin) async {
    final manifest = plugin.manifest;
    final name = manifest?.name ?? plugin.directoryName;
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Uninstall plugin?'),
            content: Text('Remove $name from this device?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Uninstall'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    try {
      await _manager.uninstall(plugin.directoryName);
      _showMessage('Uninstalled $name.');
    } on PluginException catch (e) {
      _showMessage(e.message, isError: true);
    } catch (e) {
      _showMessage('Could not uninstall plugin: $e', isError: true);
    } finally {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plugin manager'),
        centerTitle: false,
      ),
      body: FutureBuilder<List<InstalledPlugin>>(
        future: _plugins,
        builder: (context, snapshot) {
          final plugins = snapshot.data ?? const <InstalledPlugin>[];
          final loading = snapshot.connectionState != ConnectionState.done;

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF322A63), Color(0xFF211D2B)],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0x558B7CFF)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0x338B7CFF),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.extension_rounded,
                          color: Color(0xFFBDB2FF),
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Your sources, your way',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add anime and manga sources by importing a plugin ZIP. '
                        'Plugins are validated before installation.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFFD8D1F4),
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _installZip,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.upload_file_rounded),
                          label: Text(
                            _busy ? 'Installing plugin…' : 'Install from ZIP',
                          ),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            backgroundColor: const Color(0xFF8B7CFF),
                            foregroundColor: const Color(0xFF19152E),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 15,
                            color: const Color(0xFFD8D1F4).withValues(alpha: .8),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'ZIP must include manifest.json and its entry file',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: const Color(0xFFD8D1F4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Installed plugins',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('${plugins.length}'),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Refresh plugins',
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 36),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snapshot.hasError)
                  _EmptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'Could not load plugins',
                    description: '${snapshot.error}',
                    actionLabel: 'Try again',
                    onAction: _reload,
                  )
                else if (plugins.isEmpty)
                  const _EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'No plugins yet',
                    description:
                        'Import a plugin ZIP to add your first source.',
                  )
                else
                  ...plugins.map(
                    (plugin) => _PluginCard(
                      plugin: plugin,
                      onOpen: plugin.isValid
                          ? () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => PluginSourcePage(
                                    manifest: plugin.manifest!,
                                  ),
                                ),
                              )
                          : null,
                      onUninstall: () => _uninstall(plugin),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PluginCard extends StatelessWidget {
  const _PluginCard({
    required this.plugin,
    required this.onOpen,
    required this.onUninstall,
  });

  final InstalledPlugin plugin;
  final VoidCallback? onOpen;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final manifest = plugin.manifest;
    final valid = plugin.isValid;
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: valid
                      ? const Color(0x228B7CFF)
                      : const Color(0x22FF6B81),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  valid
                      ? Icons.extension_rounded
                      : Icons.warning_amber_rounded,
                  color: valid
                      ? const Color(0xFFBDB2FF)
                      : const Color(0xFFFF8A9A),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      manifest?.name ?? plugin.directoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      valid
                          ? 'Version ${manifest!.version} · ${manifest.capabilities.length} capabilities'
                          : plugin.error!.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: valid
                            ? theme.colorScheme.onSurfaceVariant
                            : const Color(0xFFFF8A9A),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Uninstall plugin',
                onPressed: onUninstall,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      child: Column(
        children: [
          Icon(icon, size: 42, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
