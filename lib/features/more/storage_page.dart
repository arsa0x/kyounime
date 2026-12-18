import 'package:kyounime/core/storage/storage_service.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class StoragePage extends StatefulWidget {
  const StoragePage({this.service, super.key});

  final StorageService? service;

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  late final StorageService _service;
  late Future<StorageUsage> _usage;
  bool _isClearing = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? StorageService.instance;
    _usage = _service.getUsage();
  }

  void _refresh() {
    setState(() {
      _usage = _service.getUsage();
    });
  }

  Future<void> _clearTemporaryCache() async {
    final confirmed = await _confirm(
      title: 'Clear temporary files?',
      message:
          'This removes files from the app temporary directory. These files '
          'are disposable and may be recreated when needed. Bookmarks, '
          'watch/read progress, preferences, and installed extensions are '
          'stored elsewhere and will not be removed.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isClearing = true);
    try {
      await _service.clearTemporaryCache();
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Temporary files cleared.')),
      );
    } catch (error) {
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not clear temporary files: $error')),
      );
    } finally {
      if (mounted) setState(() => _isClearing = false);
    }
  }

  Future<void> _clearImageCache() async {
    final confirmed = await _confirm(
      title: 'Clear image memory cache?',
      message:
          'This releases decoded images from memory. Images will be loaded '
          'again when needed. No files or library data will be deleted.',
    );
    if (!confirmed || !mounted) return;

    _service.clearImageCache();
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Image memory cache cleared.')),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Clear'),
              ),
            ],
          ),
        ) ??
        false;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage'),
        actions: [
          IconButton(
            tooltip: 'Refresh storage usage',
            onPressed: _isClearing ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<StorageUsage>(
        future: _usage,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _StorageMessage(
              message: 'Could not read storage usage: ${snapshot.error}',
              onRetry: _refresh,
            );
          }

          final usage = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _sectionTitle(context, 'Application data'),
              const SizedBox(height: 8),
              _StorageGroup(
                children: [
                  _StorageTile(
                    icon: Icons.storage_outlined,
                    title: 'Database',
                    subtitle: 'Preferences, bookmarks and viewing progress',
                    value: _formatBytes(usage.databaseBytes),
                  ),
                  _StorageTile(
                    icon: Icons.extension_outlined,
                    title: 'Installed extensions',
                    subtitle: 'Extension packages and their files',
                    value: _formatBytes(usage.extensionBytes),
                    showDivider: false,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionTitle(context, 'Cache'),
              const SizedBox(height: 8),
              _StorageGroup(
                children: [
                  _StorageTile(
                    icon: Icons.folder_open_outlined,
                    title: 'Temporary files',
                    subtitle: 'Files in the platform temporary directory',
                    value: _formatBytes(usage.temporaryBytes),
                    trailing: TextButton(
                      onPressed: _isClearing ? null : _clearTemporaryCache,
                      child: const Text('Clear'),
                    ),
                  ),
                  _StorageTile(
                    icon: Icons.image_outlined,
                    title: 'Image memory cache',
                    subtitle:
                        '${usage.imageCacheEntries} decoded image entries · RAM',
                    value: _formatBytes(usage.imageCacheBytes),
                    trailing: TextButton(
                      onPressed: _clearImageCache,
                      child: const Text('Clear'),
                    ),
                    showDivider: false,
                  ),
                ],
              ),
              if (_isClearing) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              const SizedBox(height: 12),
              Text(
                'Database and installed extensions are shown for reference '
                'and are not removed by cache cleanup.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.overlay1,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      );
}

class _StorageGroup extends StatelessWidget {
  const _StorageGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.mantle,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(children: children),
      );
}

class _StorageTile extends StatelessWidget {
  const _StorageTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    this.trailing,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final Widget? trailing;
  final bool showDivider;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          ListTile(
            leading: Icon(icon, color: AppColors.subtext0),
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: trailing ??
                Text(
                  value,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
            dense: true,
          ),
          if (showDivider)
            const Padding(
              padding: EdgeInsets.only(left: 48),
              child: Divider(
                height: 1,
                thickness: 1,
                color: AppColors.surface0,
              ),
            ),
        ],
      );
}

class _StorageMessage extends StatelessWidget {
  const _StorageMessage({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
}
