import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/providers/source_configuration_provider.dart';
import 'package:kyounime/storage/preferences/source_configuration_preference.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class User extends ConsumerStatefulWidget {
  const User({super.key});

  @override
  ConsumerState<User> createState() => _UserState();
}

class _UserState extends ConsumerState<User> {
  late final Map<AnimeSourceKind, TextEditingController> _urlControllers;
  late AnimeSourceKind _preferredSource;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final urls = ref.read(sourceBaseUrlProvider);
    _preferredSource = ref.read(preferredAnimeSourceProvider);
    _urlControllers = {
      for (final source in AnimeSourceKind.values)
        source: TextEditingController(text: urls[source] ?? ''),
    };
  }

  @override
  void dispose() {
    for (final controller in _urlControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _sourceName(AnimeSourceKind source) {
    return switch (source) {
      AnimeSourceKind.otakudesu => 'Otakudesu',
      AnimeSourceKind.alqanime => 'Alqanime',
      AnimeSourceKind.animein => 'Animein',
      AnimeSourceKind.mynimeku => 'Mynimeku',
      AnimeSourceKind.nekopoi => 'Nekopoi',
    };
  }

  Future<void> _save() async {
    final values = <AnimeSourceKind, String>{};

    for (final source in AnimeSourceKind.values) {
      final value = _urlControllers[source]!.text.trim();
      final uri = Uri.tryParse(value);
      if (uri == null ||
          !uri.hasAuthority ||
          (uri.scheme != 'https' && uri.scheme != 'http')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Enter a valid HTTP or HTTPS URL for ${_sourceName(source)}.'),
          ),
        );
        return;
      }
      values[source] = value.replaceFirst(RegExp(r'/+$'), '');
    }

    setState(() => _isSaving = true);
    try {
      for (final entry in values.entries) {
        await ref
            .read(sourceBaseUrlProvider.notifier)
            .setBaseUrl(entry.key, entry.value);
      }
      await ref
          .read(preferredAnimeSourceProvider.notifier)
          .setSource(_preferredSource);
      ref.invalidate(animeRepositoryProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Source configuration saved.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save configuration: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _resetDefaults() {
    setState(() {
      for (final source in AnimeSourceKind.values) {
        _urlControllers[source]!.text = defaultSourceBaseUrls[source]!;
      }
      _preferredSource = AnimeSourceKind.otakudesu;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final currentUrls = ref.watch(sourceBaseUrlProvider);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Text(
            'Settings',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Choose your preferred anime source and configure the base URL used by each provider.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          _sectionTitle(context, 'Preferred source'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Default anime source'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<AnimeSourceKind>(
                    value: _preferredSource,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.public),
                    ),
                    items: AnimeSourceKind.values
                        .map(
                          (source) => DropdownMenuItem(
                            value: source,
                            child: Text(_sourceName(source)),
                          ),
                        )
                        .toList(),
                    onChanged: (source) {
                      if (source != null) {
                        setState(() => _preferredSource = source);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This preference is used as the default source where supported. Some sections may only work with sources that provide that content type.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionTitle(context, 'Source configuration'),
          const SizedBox(height: 8),
          ...AnimeSourceKind.values.map((source) {
            final changed = currentUrls[source] != _urlControllers[source]!.text.trim();
            return Card(
              key: ValueKey(source),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: colors.secondaryContainer,
                          child: Icon(
                            Icons.language,
                            size: 18,
                            color: colors.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _sourceName(source),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (changed)
                          const Icon(Icons.edit_outlined, size: 18),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _urlControllers[source],
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(
                        labelText: 'Base URL',
                        hintText: 'https://example.com',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.link),
                      ),
                    ),
                    if (source == AnimeSourceKind.animein) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Animein currently uses a proxy endpoint, so keep the full endpoint path if your server requires it.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_isSaving ? 'Saving...' : 'Save configuration'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _resetDefaults,
            icon: const Icon(Icons.restart_alt),
            label: const Text('Restore default values'),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
