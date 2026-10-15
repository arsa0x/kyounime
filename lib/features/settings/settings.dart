import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/providers/anime_source_provider.dart';
import 'package:kyounime/providers/source_configuration_provider.dart';
import 'package:kyounime/storage/preferences/anime_source_preference.dart';
import 'package:kyounime/storage/preferences/source_configuration_preference.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class SourceSettingsPage extends ConsumerStatefulWidget {
  const SourceSettingsPage({super.key});

  @override
  ConsumerState<SourceSettingsPage> createState() => _SourceSettingsPageState();
}

class _SourceSettingsPageState extends ConsumerState<SourceSettingsPage> {
  late final Map<AnimeSourceKind, TextEditingController> _urlControllers;
  late final TextEditingController _animeinRefererController;
  late final TextEditingController _animeinUserAgentController;
  late final TextEditingController _animeinProxySecretController;
  late AnimeSourceKind _preferredSource;
  bool _showAnimeinAdvanced = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final urls = ref.read(sourceBaseUrlProvider);
    final preferences = ref.read(sourceConfigurationPreferencesProvider);
    _preferredSource = ref.read(preferredAnimeSourceProvider);
    _urlControllers = {
      for (final source in AnimeSourceKind.values)
        source: TextEditingController(text: urls[source] ?? ''),
    };
    _animeinRefererController = TextEditingController(
      text: preferences.getAnimeinReferer(),
    );
    _animeinUserAgentController = TextEditingController(
      text: preferences.getAnimeinUserAgent(),
    );
    _animeinProxySecretController = TextEditingController(
      text: preferences.getAnimeinProxySecret(),
    );
  }

  @override
  void dispose() {
    for (final controller in _urlControllers.values) {
      controller.dispose();
    }
    _animeinRefererController.dispose();
    _animeinUserAgentController.dispose();
    _animeinProxySecretController.dispose();
    super.dispose();
  }

  String _sourceName(AnimeSourceKind source) => switch (source) {
    AnimeSourceKind.otakudesu => 'Otakudesu',
    AnimeSourceKind.alqanime => 'Alqanime',
    AnimeSourceKind.animein => 'Animein',
    AnimeSourceKind.mynimeku => 'Mynimeku',
    AnimeSourceKind.nekopoi => 'Nekopoi',
  };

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
            content: Text(
              'Enter a valid HTTP or HTTPS URL for ${_sourceName(source)}.',
            ),
          ),
        );
        return;
      }
      values[source] = value.replaceFirst(RegExp(r'/+$'), '');
    }

    final referer = _animeinRefererController.text.trim();
    final refererUri = Uri.tryParse(referer);
    if (referer.isNotEmpty &&
        (refererUri == null ||
            !refererUri.hasAuthority ||
            (refererUri.scheme != 'https' && refererUri.scheme != 'http'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Animein Referer must be a valid HTTP/HTTPS URL.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      for (final entry in values.entries) {
        await ref
            .read(sourceBaseUrlProvider.notifier)
            .setBaseUrl(entry.key, entry.value);
      }
      final preferences = ref.read(sourceConfigurationPreferencesProvider);
      await preferences.setAnimeinReferer(referer);
      await preferences.setAnimeinUserAgent(_animeinUserAgentController.text.trim());
      await preferences.setAnimeinProxySecret(_animeinProxySecretController.text.trim());
      await ref
          .read(preferredAnimeSourceProvider.notifier)
          .setSource(_preferredSource);
      ref.invalidate(animeRepositoryProvider);

      // Apply the preferred source to each home section when it supports it.
      final repository = ref.read(animeRepositoryProvider);
      final sectionSources = <HomeSectionCategory, List<AnimeSourceKind>>{
        HomeSectionCategory.trending: repository.getTrendingSources(),
        HomeSectionCategory.ongoing: repository.getOngoingSources(),
        HomeSectionCategory.complete: repository.getComlpeteSources(),
      };
      final sectionNotifier = ref.read(animeSourceStateProvider.notifier);
      for (final entry in sectionSources.entries) {
        final available = entry.value;
        if (available.isEmpty) continue;
        final selected = available.contains(_preferredSource)
            ? _preferredSource
            : available.contains(sectionNotifier.getSource(entry.key))
            ? sectionNotifier.getSource(entry.key)
            : available.first;
        await sectionNotifier.setSource(entry.key, selected);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Source settings saved.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save settings: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _restoreDefaults() {
    setState(() {
      for (final source in AnimeSourceKind.values) {
        _urlControllers[source]!.text = defaultSourceBaseUrls[source]!;
      }
      _preferredSource = AnimeSourceKind.otakudesu;
      _animeinRefererController.text = defaultAnimeinReferer;
      _animeinUserAgentController.text = defaultAnimeinUserAgent;
      _animeinProxySecretController.text = defaultAnimeinProxySecret;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to profile',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Source settings'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Text(
              'Anime sources',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose the default source and configure each provider. Some sources need extra connection details.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Preferred source', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<AnimeSourceKind>(
                      value: _preferredSource,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.public),
                      ),
                      items: AnimeSourceKind.values
                          .map((source) => DropdownMenuItem(
                                value: source,
                                child: Text(_sourceName(source)),
                              ))
                          .toList(),
                      onChanged: (source) {
                        if (source != null) setState(() => _preferredSource = source);
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Used as the default where the source supports that feature.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Provider URLs', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ...AnimeSourceKind.values.map((source) => Card(
                  key: ValueKey(source),
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.language),
                            const SizedBox(width: 10),
                            Text(
                              _sourceName(source),
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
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
                            'Animein uses a proxy endpoint. Configure its request headers below if your endpoint requires them.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => setState(
                              () => _showAnimeinAdvanced = !_showAnimeinAdvanced,
                            ),
                            icon: Icon(_showAnimeinAdvanced
                                ? Icons.expand_less
                                : Icons.tune),
                            label: Text(_showAnimeinAdvanced
                                ? 'Hide additional configuration'
                                : 'Additional configuration'),
                          ),
                          if (_showAnimeinAdvanced) ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: _animeinRefererController,
                              keyboardType: TextInputType.url,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Referer',
                                hintText: 'https://example.com',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _animeinUserAgentController,
                              decoration: const InputDecoration(
                                labelText: 'User-Agent',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _animeinProxySecretController,
                              obscureText: true,
                              decoration: const InputDecoration(
                                labelText: 'Proxy secret',
                                helperText: 'Leave unchanged unless your proxy uses a different secret.',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                )),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2)
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_isSaving ? 'Saving...' : 'Save settings'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _restoreDefaults,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Restore defaults'),
            ),
          ],
        ),
      ),
    );
  }
}
