import 'package:flutter/material.dart';
import 'package:kyounime/app/locator.dart';
import 'package:kyounime/plugins/models.dart';
import 'package:kyounime/plugins/plugin_manager.dart';

class PluginCatalogPage extends StatefulWidget {
  const PluginCatalogPage({super.key, required this.manifest});
  final PluginManifest manifest;

  @override
  State<PluginCatalogPage> createState() => _PluginCatalogPageState();
}

class _PluginCatalogPageState extends State<PluginCatalogPage> {
  late Future<List<CatalogItem>> _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = locator<PluginManager>().getCatalog(widget.manifest);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.manifest.name)),
      body: FutureBuilder<List<CatalogItem>>(
        future: _items,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            final e = snap.error;
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e is PluginException ? e.message : '$e',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final items = snap.data!;
          if (items.isEmpty) {
            return const Center(child: Text('Plugin returned no items'));
          }
          return ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) => ListTile(
              leading: items[i].coverUrl == null
                  ? const Icon(Icons.image_not_supported)
                  : Image.network(
                      items[i].coverUrl!,
                      width: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                    ),
              title: Text(items[i].title),
              subtitle: items[i].description == null
                  ? null
                  : Text(
                      items[i].description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          );
        },
      ),
    );
  }
}
