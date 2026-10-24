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

  void _reload() {
    setState(() {
      _plugins = _manager.discoverPlugins();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on PluginException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kyounime')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _run(_manager.installExamplePlugin),
        icon: const Icon(Icons.add),
        label: const Text('Install example'),
      ),
      body: FutureBuilder<List<InstalledPlugin>>(
        future: _plugins,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final plugins = snap.data ?? const [];
          if (plugins.isEmpty) {
            return const Center(child: Text('No plugins installed'));
          }
          return ListView(
            children: [
              for (final plugin in plugins)
                ListTile(
                  leading: Icon(
                    plugin.isValid ? Icons.extension : Icons.error_outline,
                  ),
                  title: Text(plugin.manifest?.name ?? plugin.directoryName),
                  subtitle: Text(
                    plugin.isValid
                        ? 'v${plugin.manifest!.version}'
                        : plugin.error!.message,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () =>
                        _run(() => _manager.uninstall(plugin.directoryName)),
                  ),
                  onTap: plugin.isValid
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                PluginSourcePage(manifest: plugin.manifest!),
                          ),
                        )
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
