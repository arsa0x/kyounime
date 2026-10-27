import 'package:flutter/material.dart';

class InstalledExtensionPage extends StatefulWidget {
  const InstalledExtensionPage({super.key});

  @override
  State<InstalledExtensionPage> createState() => _InstalledExtensionPageState();
}

class _InstalledExtensionPageState extends State<InstalledExtensionPage> {
  final _searchController = TextEditingController();

  String _searchQuery = '';
  _ExtensionFilter _filter = _ExtensionFilter.all;

  final List<_InstalledExtension> _extensions = [
    _InstalledExtension(
      id: 'anilist',
      name: 'AniList',
      version: '1.0.0',
      description: 'Browse anime and manga from AniList.',
      type: 'Anime',
      enabled: true,
    ),
    _InstalledExtension(
      id: 'manga-source',
      name: 'Manga Source',
      version: '1.2.0',
      description: 'Discover and read manga from various categories.',
      type: 'Manga',
      enabled: true,
    ),
    _InstalledExtension(
      id: 'anime-source',
      name: 'Anime Source',
      version: '0.9.0',
      description: 'Search and stream anime episodes.',
      type: 'Anime',
      enabled: false,
    ),
  ];

  List<_InstalledExtension> get _filteredExtensions {
    return _extensions.where((extension) {
      final matchesSearch =
          extension.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          extension.description.toLowerCase().contains(
            _searchQuery.toLowerCase(),
          );

      final matchesFilter = switch (_filter) {
        _ExtensionFilter.all => true,
        _ExtensionFilter.enabled => extension.enabled,
        _ExtensionFilter.disabled => !extension.enabled,
      };

      return matchesSearch && matchesFilter;
    }).toList();
  }

  int get _enabledCount => _extensions.where((e) => e.enabled).length;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extensions = _filteredExtensions;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Installed extensions',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Manage your installed sources and extensions.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              tooltip: 'Refresh extensions',
              onPressed: () {
                // TODO: Reload installed extensions.
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // Summary
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SummaryItem(
                  label: 'Installed',
                  value: '${_extensions.length}',
                  icon: Icons.extension_outlined,
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: colorScheme.outlineVariant,
              ),
              Expanded(
                child: _SummaryItem(
                  label: 'Enabled',
                  value: '$_enabledCount',
                  icon: Icons.check_circle_outline,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // Search
        TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() => _searchQuery = value.trim());
          },
          decoration: InputDecoration(
            hintText: 'Search extensions',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: const Icon(Icons.close),
                  )
                : null,
            filled: true,
            fillColor: colorScheme.surfaceContainerLow,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),

        const SizedBox(height: 16),

        // Filter and count
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: _filter == _ExtensionFilter.all,
                      onSelected: () => _setFilter(_ExtensionFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Enabled',
                      selected: _filter == _ExtensionFilter.enabled,
                      onSelected: () => _setFilter(_ExtensionFilter.enabled),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Disabled',
                      selected: _filter == _ExtensionFilter.disabled,
                      onSelected: () => _setFilter(_ExtensionFilter.disabled),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Text(
          '${extensions.length} ${extensions.length == 1 ? 'extension' : 'extensions'}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),

        const SizedBox(height: 12),

        // Extension list
        if (extensions.isEmpty)
          _EmptyState(
            hasExtensions: _extensions.isNotEmpty,
            query: _searchQuery,
            onClear: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          )
        else
          ...extensions.map(
            (extension) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ExtensionCard(
                extension: extension,
                onToggle: (enabled) {
                  setState(() => extension.enabled = enabled);
                },
                onDetails: () => _showDetails(extension),
                onUninstall: () => _confirmUninstall(extension),
              ),
            ),
          ),

        const SizedBox(height: 16),
      ],
    );
  }

  void _setFilter(_ExtensionFilter filter) {
    setState(() => _filter = filter);
  }

  void _showDetails(_InstalledExtension extension) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _ExtensionIcon(enabled: extension.enabled, size: 56),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            extension.name,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Version ${extension.version}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'About',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(extension.description, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 20),
                _DetailRow(label: 'ID', value: extension.id),
                _DetailRow(label: 'Type', value: extension.type),
                _DetailRow(
                  label: 'Status',
                  value: extension.enabled ? 'Enabled' : 'Disabled',
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmUninstall(_InstalledExtension extension) async {
    final shouldUninstall = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Uninstall extension?'),
          content: Text(
            'Are you sure you want to uninstall "${extension.name}"?',
          ),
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
        );
      },
    );

    if (shouldUninstall != true || !mounted) return;

    setState(() => _extensions.remove(extension));

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('${extension.name} uninstalled')));
  }
}

enum _ExtensionFilter { all, enabled, disabled }

class _InstalledExtension {
  _InstalledExtension({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.type,
    required this.enabled,
  });

  final String id;
  final String name;
  final String version;
  final String description;
  final String type;
  bool enabled;
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        Icon(icon, size: 24, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExtensionCard extends StatelessWidget {
  const _ExtensionCard({
    required this.extension,
    required this.onToggle,
    required this.onDetails,
    required this.onUninstall,
  });

  final _InstalledExtension extension;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDetails;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ExtensionIcon(enabled: extension.enabled),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      extension.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'v${extension.version} · ${extension.type}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      extension.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'More options',
                onSelected: (value) {
                  switch (value) {
                    case 'details':
                      onDetails();
                    case 'uninstall':
                      onUninstall();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'details',
                    child: ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('Details'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'uninstall',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text('Uninstall'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: colorScheme.outlineVariant),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                extension.enabled
                    ? Icons.check_circle_outline
                    : Icons.pause_circle_outline,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  extension.enabled ? 'Enabled' : 'Disabled',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Switch.adaptive(value: extension.enabled, onChanged: onToggle),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExtensionIcon extends StatelessWidget {
  const _ExtensionIcon({required this.enabled, this.size = 52});

  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(
        Icons.extension_outlined,
        size: size * 0.48,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasExtensions,
    required this.query,
    required this.onClear,
  });

  final bool hasExtensions;
  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final title = !hasExtensions
        ? 'No extensions installed'
        : 'No extensions found';

    final description = !hasExtensions
        ? 'Extensions you install will appear here.'
        : 'Try a different search or filter.';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        children: [
          Icon(
            Icons.extension_off_outlined,
            size: 48,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (query.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onClear, child: const Text('Clear search')),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
