import 'package:flutter/material.dart';
import 'package:kyounime/app/locator.dart';
import 'package:kyounime/plugins/models.dart';
import 'package:kyounime/plugins/plugin_manager.dart';

/// The screen of one plugin ("source"). Nothing here is hard-wired to a
/// plugin: tabs, the search button, the detail screen and the stream picker
/// each appear only if the manifest declares the matching capability.
class PluginSourcePage extends StatelessWidget {
  const PluginSourcePage({super.key, required this.manifest});

  final PluginManifest manifest;

  @override
  Widget build(BuildContext context) {
    final manager = locator<PluginManager>();
    final tabs = manifest.browseCapabilities; // catalog/trending/ongoing/completed
    final searchButton = manifest.supports(PluginCapability.search)
        ? IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _SearchPage(manifest: manifest),
              ),
            ),
          )
        : null;

    if (tabs.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(manifest.name),
          actions: [if (searchButton != null) searchButton],
        ),
        body: const Center(child: Text('This source only offers search.')),
      );
    }

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(manifest.name),
          actions: [if (searchButton != null) searchButton],
          bottom: tabs.length > 1
              ? TabBar(tabs: [for (final c in tabs) Tab(text: _title(c))])
              : null,
        ),
        body: TabBarView(
          children: [
            for (final c in tabs)
              _PagedItems(
                key: ValueKey(c),
                manifest: manifest,
                load: (page) => manager.browse(manifest, c, page: page),
              ),
          ],
        ),
      ),
    );
  }
}

String _title(PluginCapability c) => c.key[0].toUpperCase() + c.key.substring(1);

// ---------------------------------------------------------------------------
// Lists

typedef _Loader = Future<PluginPage<CatalogItem>> Function(int page);

/// An infinite list driven by a capability's `{ items, hasNext }` pages.
class _PagedItems extends StatefulWidget {
  const _PagedItems({super.key, required this.manifest, required this.load});

  final PluginManifest manifest;
  final _Loader load;

  @override
  State<_PagedItems> createState() => _PagedItemsState();
}

class _PagedItemsState extends State<_PagedItems>
    with AutomaticKeepAliveClientMixin {
  final List<CatalogItem> _items = [];
  int _page = 0;
  bool _hasNext = true;
  bool _loading = false;
  Object? _error;

  // Keep loaded tabs alive: re-creating them would re-run the plugin.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.load(_page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _items.addAll(result.items);
        _hasNext = result.hasNext;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_items.isEmpty) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      final error = _error;
      if (error != null) return _ErrorView(error: error, onRetry: _loadMore);
      return const Center(child: Text('Nothing here'));
    }
    return ListView.builder(
      itemCount: _items.length + 1,
      itemBuilder: (context, i) {
        if (i < _items.length) {
          return _ItemTile(manifest: widget.manifest, item: _items[i]);
        }
        final error = _error;
        if (_loading) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (error != null) return _ErrorView(error: error, onRetry: _loadMore);
        if (_hasNext) {
          return TextButton(
            onPressed: _loadMore,
            child: const Text('Load more'),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.manifest, required this.item});

  final PluginManifest manifest;
  final CatalogItem item;

  VoidCallback? _onTap(BuildContext context) {
    if (manifest.supports(PluginCapability.detail)) {
      return () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PluginDetailPage(manifest: manifest, item: item),
            ),
          );
    }
    if (manifest.supports(PluginCapability.streams)) {
      return () => showStreamsSheet(context, manifest, item.id);
    }
    return null; // a list-only source: items are just shown
  }

  @override
  Widget build(BuildContext context) {
    final cover = item.coverUrl;
    final description = item.description;
    return ListTile(
      leading: cover == null
          ? const Icon(Icons.image_not_supported)
          : Image.network(
              cover,
              width: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
            ),
      title: Text(item.title),
      subtitle: description == null
          ? null
          : Text(description, maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: _onTap(context),
    );
  }
}

// ---------------------------------------------------------------------------
// Search (capability: search)

class _SearchPage extends StatefulWidget {
  const _SearchPage({required this.manifest});

  final PluginManifest manifest;

  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final manager = locator<PluginManager>();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search',
            border: InputBorder.none,
          ),
          onSubmitted: (value) => setState(() => _query = value.trim()),
        ),
      ),
      body: _query.isEmpty
          ? const Center(child: Text('Type something and press search'))
          : _PagedItems(
              key: ValueKey(_query), // a new query starts a fresh list
              manifest: widget.manifest,
              load: (page) => manager.search(widget.manifest, _query, page: page),
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Detail (capability: detail)

class PluginDetailPage extends StatefulWidget {
  const PluginDetailPage({
    super.key,
    required this.manifest,
    required this.item,
  });

  final PluginManifest manifest;
  final CatalogItem item;

  @override
  State<PluginDetailPage> createState() => _PluginDetailPageState();
}

class _PluginDetailPageState extends State<PluginDetailPage> {
  late Future<ItemDetail> _detail;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _detail = locator<PluginManager>().detail(widget.manifest, widget.item.id);
  }

  @override
  Widget build(BuildContext context) {
    final manifest = widget.manifest;
    final canStream = manifest.supports(PluginCapability.streams);
    return Scaffold(
      appBar: AppBar(title: Text(widget.item.title)),
      body: FutureBuilder<ItemDetail>(
        future: _detail,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final error = snap.error;
          if (error != null) {
            return _ErrorView(error: error, onRetry: () => setState(_load));
          }
          final d = snap.data!;
          final cover = d.item.coverUrl;
          final description = d.item.description;
          final status = d.status;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (cover != null)
                Image.network(
                  cover,
                  height: 220,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                ),
              const SizedBox(height: 12),
              Text(d.item.title, style: Theme.of(context).textTheme.headlineSmall),
              if (status != null) Text(status),
              if (d.genres.isNotEmpty)
                Wrap(
                  spacing: 6,
                  children: [for (final g in d.genres) Chip(label: Text(g))],
                ),
              if (description != null) ...[
                const SizedBox(height: 12),
                Text(description),
              ],
              const Divider(height: 32),
              if (d.episodes.isEmpty && canStream)
                FilledButton.icon(
                  onPressed: () => showStreamsSheet(context, manifest, d.item.id),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Watch'),
                ),
              for (final e in d.episodes)
                ListTile(
                  title: Text(e.title),
                  trailing: canStream ? const Icon(Icons.play_arrow) : null,
                  onTap: canStream
                      ? () => showStreamsSheet(context, manifest, e.id)
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Streams (capabilities: streams, resolve)

Future<void> showStreamsSheet(
  BuildContext context,
  PluginManifest manifest,
  String id,
) =>
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => _StreamsSheet(manifest: manifest, id: id),
    );

class _StreamsSheet extends StatefulWidget {
  const _StreamsSheet({required this.manifest, required this.id});

  final PluginManifest manifest;
  final String id;

  @override
  State<_StreamsSheet> createState() => _StreamsSheetState();
}

class _StreamsSheetState extends State<_StreamsSheet> {
  late Future<List<StreamSource>> _sources;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _sources = locator<PluginManager>().streams(widget.manifest, widget.id);
  }

  Future<void> _open(StreamSource source) async {
    try {
      final stream =
          await locator<PluginManager>().resolve(widget.manifest, source);
      if (!mounted) return;
      // This is where the stream goes to your video player. For now, show it.
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(source.label),
          content: SelectableText(
            '${stream.url}\n\ntype: ${stream.type ?? 'unknown'}'
            '\nheaders: ${stream.headers}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is PluginException ? e.message : '$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<List<StreamSource>>(
        future: _sources,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final error = snap.error;
          if (error != null) {
            return _ErrorView(error: error, onRetry: () => setState(_load));
          }
          final sources = snap.data!;
          if (sources.isEmpty) {
            return const SizedBox(
              height: 160,
              child: Center(child: Text('No streams found')),
            );
          }
          return ListView(
            shrinkWrap: true,
            children: [
              for (final s in sources)
                ListTile(
                  leading: const Icon(Icons.play_circle_outline),
                  title: Text(s.label),
                  onTap: () => _open(s),
                ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final e = error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              e is PluginException ? e.message : '$e',
              textAlign: TextAlign.center,
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
