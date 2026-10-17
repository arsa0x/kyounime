import 'package:flutter/material.dart';
import '../models/catalog_item.dart';
import '../models/plugin_manifest.dart';
import '../services/plugin_manager.dart';

class PluginsPage extends StatefulWidget {
  const PluginsPage({super.key});
  @override
  State<PluginsPage> createState() => _PluginsPageState();
}

class _PluginsPageState extends State<PluginsPage> {
  final _manager = PluginManager();
  List<PluginManifest> _plugins = const [];
  List<CatalogItem> _catalog = const [];
  String? _activePlugin;
  String? _error;
  bool _busy = false;

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    setState(() { _busy = true; _error = null; });
    try {
      final plugins = await _manager.discover();
      if (!mounted) return;
      setState(() { _plugins = plugins; _busy = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _busy = false; });
    }
  }

  Future<void> _installExample() async {
    setState(() { _busy = true; _error = null; });
    try {
      await _manager.installExample();
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Example plugin installed.')));
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _busy = false; });
    }
  }

  Future<void> _loadCatalog(PluginManifest plugin) async {
    setState(() { _busy = true; _error = null; _activePlugin = plugin.id; _catalog = const []; });
    try {
      final catalog = await _manager.getCatalog(plugin.id);
      if (!mounted) return;
      setState(() { _catalog = catalog; _busy = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = error.toString(); _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('JavaScript plugins')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Embedded QuickJS runtime · Plugin API v1', style: TextStyle(color: colors.onSurfaceVariant)),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _busy ? null : _installExample, icon: const Icon(Icons.download_outlined), label: const Text('Install example plugin')),
          OutlinedButton.icon(onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh), label: const Text('Discover installed plugins')),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Card(color: colors.errorContainer, child: Padding(
            padding: const EdgeInsets.all(12), child: Text(_error!, style: TextStyle(color: colors.onErrorContainer)))),
          const SizedBox(height: 16),
          Text('Installed plugins', style: Theme.of(context).textTheme.titleMedium),
          if (_plugins.isEmpty && !_busy) const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No valid plugins installed yet. Install the example to try the pipeline.')),
          for (final plugin in _plugins) Card(child: ListTile(
            leading: const Icon(Icons.extension_outlined),
            title: Text(plugin.name),
            subtitle: Text('${plugin.id} · v${plugin.version} · API ${plugin.apiVersion}'),
            trailing: const Icon(Icons.play_arrow),
            onTap: _busy ? null : () => _loadCatalog(plugin))),
          if (_activePlugin != null) ...[
            const SizedBox(height: 16),
            Text('Catalog', style: Theme.of(context).textTheme.titleMedium),
            if (_catalog.isEmpty && !_busy) const Padding(
              padding: EdgeInsets.symmetric(vertical: 12), child: Text('The plugin returned an empty catalog.')),
            for (final item in _catalog) Card(child: ListTile(
              leading: const Icon(Icons.movie_outlined),
              title: Text(item.title),
              subtitle: item.description == null ? null : Text(item.description!),
              trailing: Text(item.id, style: Theme.of(context).textTheme.labelSmall))),
          ],
        ],
      )),
    );
  }
}
