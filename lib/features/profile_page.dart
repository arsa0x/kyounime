import 'package:flutter/material.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Personal library
        _SectionTitle(title: 'Your library'),
        const SizedBox(height: 8),
        _ProfileTile(
          icon: Icons.bookmark_border_rounded,
          title: 'Bookmarks',
          subtitle: 'Your saved anime and manga',
          onTap: () {},
        ),
        _ProfileTile(
          icon: Icons.history_rounded,
          title: 'Watch & reading history',
          subtitle: 'Continue where you left off',
          onTap: () {},
        ),

        const SizedBox(height: 24),

        // Application preferences
        _SectionTitle(title: 'Preferences'),
        const SizedBox(height: 8),
        _ProfileTile(
          icon: Icons.palette_outlined,
          title: 'Appearance',
          subtitle: 'Theme and display settings',
          onTap: () {},
        ),
        _ProfileTile(
          icon: Icons.extension_outlined,
          title: 'Extensions',
          subtitle: 'Manage installed sources',
          onTap: () {},
        ),
        _ProfileTile(
          icon: Icons.language_rounded,
          title: 'Language',
          subtitle: 'App language',
          onTap: () {},
        ),

        const SizedBox(height: 24),

        // About
        _SectionTitle(title: 'About'),
        const SizedBox(height: 8),
        _ProfileTile(
          icon: Icons.info_outline_rounded,
          title: 'About KyouNime',
          subtitle: 'Version and application information',
          onTap: () {
            showAboutDialog(
              context: context,
              applicationName: 'KyouNime',
              applicationVersion: '1.0.0',
              applicationIcon: const Icon(
                Icons.auto_awesome_outlined,
                size: 36,
              ),
              children: [
                const Text(
                  'Discover anime and manga from your favorite sources.',
                ),
              ],
            );
          },
        ),
        _ProfileTile(
          icon: Icons.code_rounded,
          title: 'Open source licenses',
          subtitle: 'Libraries used by this application',
          onTap: () {
            showLicensePage(context: context, applicationName: 'KyouNime');
          },
        ),

        const SizedBox(height: 28),

        Center(
          child: Text(
            'KyouNime',
            style: theme.textTheme.labelLarge?.copyWith(
              color: colors.onSurfaceVariant,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            'Made for anime and manga lovers.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: colors.onSurfaceVariant, size: 22),
      ),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: colors.onSurfaceVariant,
        size: 22,
      ),
      onTap: onTap,
    );
  }
}
