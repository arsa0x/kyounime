import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/string.dart';
import 'package:kyounime/providers/source_configuration_provider.dart';
import 'package:kyounime/widgets/panel.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class User extends ConsumerWidget {
  const User({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferredSource = ref.watch(preferredAnimeSourceProvider);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Text(
              'Profile',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  _buildProfile(context),
                  _buildPersonalization(context, preferredSource.name),
                  _buildApplication(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfile(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Panel(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: colors.primaryContainer,
            child: Icon(
              LucideIcons.user,
              size: 26,
              color: colors.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  'KyouNime User',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Your anime space',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalization(BuildContext context, String preferredSource) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const PanelTitle(
            'Personalization',
            padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
          ),
          PanelTile(
            icon: LucideIcons.database,
            title: 'Anime source',
            subtitle: 'Default source: ${preferredSource.capitalize()}',
            onTap: () => context.push('/settings/source'),
          ),
          const PanelDivider(),
          PanelTile(
            icon: LucideIcons.bookmark,
            title: 'My bookmarks',
            subtitle: 'Open your saved anime and manga',
            onTap: () => context.go('/bookmark'),
          ),
        ],
      ),
    );
  }

  Widget _buildApplication(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          const PanelTitle(
            'Application',
            padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
          ),
          PanelTile(
            icon: LucideIcons.info,
            title: 'About KyouNime',
            subtitle: 'App information',
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'KyouNime',
              applicationLegalese: 'An anime and manga discovery app.',
            ),
          ),
        ],
      ),
    );
  }
}
