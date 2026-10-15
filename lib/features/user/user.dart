import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/providers/source_configuration_provider.dart';
import 'package:kyounime_scraper/kyounime_anime.dart';

class User extends ConsumerWidget {
  const User({super.key});

  String _sourceName(AnimeSourceKind source) => switch (source) {
    AnimeSourceKind.otakudesu => 'Otakudesu',
    AnimeSourceKind.alqanime => 'Alqanime',
    AnimeSourceKind.animein => 'Animein',
    AnimeSourceKind.mynimeku => 'Mynimeku',
    AnimeSourceKind.nekopoi => 'Nekopoi',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final preferredSource = ref.watch(preferredAnimeSourceProvider);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Text(
            'Profile',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: colors.primaryContainer,
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 34,
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KyouNime User',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your anime space',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Personalization',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.secondaryContainer,
                    child: Icon(Icons.public, color: colors.onSecondaryContainer),
                  ),
                  title: const Text('Anime source'),
                  subtitle: Text('Default source: ${_sourceName(preferredSource)}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/source'),
                ),
                Divider(height: 1, color: colors.outlineVariant),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colors.secondaryContainer,
                    child: Icon(Icons.bookmark_outline, color: colors.onSecondaryContainer),
                  ),
                  title: const Text('My bookmarks'),
                  subtitle: const Text('Open your saved anime and manga'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/bookmark'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Application',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colors.surfaceContainerHighest,
                child: Icon(Icons.info_outline, color: colors.onSurfaceVariant),
              ),
              title: const Text('About KyouNime'),
              subtitle: const Text('App information'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'KyouNime',
                applicationLegalese: 'An anime and manga discovery app.',
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              'KyouNime',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
