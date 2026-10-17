import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kyounime/extensions/string.dart';
import 'package:kyounime/providers/anime_repository_provider.dart';
import 'package:kyounime/providers/anime_source_provider.dart';
import 'package:kyounime/providers/source_configuration_provider.dart';
import 'package:kyounime/storage/preferences/anime_source_preference.dart';
import 'package:kyounime/storage/preferences/source_configuration_preference.dart';
import 'package:kyounime/widgets/panel.dart';
import 'package:kyounime/widgets/source_chip.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
              'Enter a valid HTTP or HTTPS URL for '
              '${source.name.capitalize()}.',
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
        const SnackBar(
          content: Text('Animein Referer must be a valid HTTP/HTTPS URL.'),
        ),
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
      await preferences.setAnimeinUserAgent(
        _animeinUserAgentController.text.trim(),
      );
      await preferences.setAnimeinProxySecret(
        _animeinProxySecretController.text.trim(),
      );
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Source settings saved.')));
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

    // Nothing is persisted until the user saves, so say so.
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Defaults restored. Tap Save to apply.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      bottomNavigationBar: _buildActionBar(colors),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PageTopBar(title: 'Source settings'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Text(
                      'Choose the default source and configure each provider. '
                      'Some sources need extra connection details.',
                      style: TextStyle(
                        color: colors.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/settings/plugins'),
                        icon: const Icon(Icons.extension_outlined),
                        label: const Text('JavaScript plugins (MVP)'),
                      ),
                    ),
                    _buildPreferredSource(colors),
                    const PanelTitle(
                      'Provider URLs',
                      padding: EdgeInsets.only(top: 6),
                    ),
                    for (final source in AnimeSourceKind.values)
                      _buildSourcePanel(colors, source),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferredSource(ColorScheme colors) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const PanelTitle('Preferred source'),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final source in AnimeSourceKind.values)
                SourceChip(
                  label: source.name.capitalize(),
                  selected: source == _preferredSource,
                  onSelected: () => setState(() => _preferredSource = source),
                ),
            ],
          ),
          Text(
            'Used as the default where the source supports that feature.',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildSourcePanel(ColorScheme colors, AnimeSourceKind source) {
    return Panel(
      key: ValueKey(source),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            children: [
              const PanelIcon(LucideIcons.globe),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  source.name.capitalize(),
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (source == _preferredSource) const _DefaultBadge(),
            ],
          ),
          TextField(
            controller: _urlControllers[source],
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(fontSize: 13),
            decoration: panelInputDecoration(
              colors,
              label: 'Base URL',
              hint: 'https://example.com',
              icon: LucideIcons.link,
            ),
          ),
          if (source == AnimeSourceKind.animein)
            ..._buildAnimeinOptions(colors),
        ],
      ),
    );
  }

  List<Widget> _buildAnimeinOptions(ColorScheme colors) {
    return [
      Text(
        'Animein uses a proxy endpoint. Configure its request headers below '
        'if your endpoint requires them.',
        style: TextStyle(
          color: colors.onSurfaceVariant,
          fontSize: 11,
          height: 1.4,
        ),
      ),
      _buildAdvancedToggle(colors),
      if (_showAnimeinAdvanced) ...[
        TextField(
          controller: _animeinRefererController,
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontSize: 13),
          decoration: panelInputDecoration(
            colors,
            label: 'Referer',
            hint: 'https://example.com',
          ),
        ),
        TextField(
          controller: _animeinUserAgentController,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontSize: 13),
          decoration: panelInputDecoration(colors, label: 'User-Agent'),
        ),
        TextField(
          controller: _animeinProxySecretController,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontSize: 13),
          decoration: panelInputDecoration(
            colors,
            label: 'Proxy secret',
            helper:
                'Leave unchanged unless your proxy uses a different secret.',
          ),
        ),
      ],
    ];
  }

  Widget _buildAdvancedToggle(ColorScheme colors) {
    return Material(
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () =>
            setState(() => _showAnimeinAdvanced = !_showAnimeinAdvanced),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(
                LucideIcons.slidersHorizontal,
                size: 15,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _showAnimeinAdvanced
                      ? 'Hide additional configuration'
                      : 'Additional configuration',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                _showAnimeinAdvanced
                    ? LucideIcons.chevronUp
                    : LucideIcons.chevronDown,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pinned below the scrolling content so saving is always one tap away,
  /// however long the provider list gets.
  Widget _buildActionBar(ColorScheme colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          top: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isSaving ? null : _restoreDefaults,
                  icon: const Icon(LucideIcons.rotateCcw, size: 16),
                  label: const Text('Restore defaults'),
                ),
              ),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.save, size: 16),
                  label: Text(_isSaving ? 'Saving...' : 'Save settings'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Marks the provider that is currently selected as the preferred source.
class _DefaultBadge extends StatelessWidget {
  const _DefaultBadge();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.primary),
      ),
      child: Text(
        'Default',
        style: TextStyle(
          color: colors.primary,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
