import 'package:go_router/go_router.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('More'),
        actions: [
          IconButton(
            tooltip: 'About KyouNime',
            onPressed: () => _showAbout(context),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const _MoreProfileCard(),
          const SizedBox(height: 28),
          const _MoreSectionTitle(
            title: 'Personalization',
            subtitle: 'Make KyouNime feel like yours',
          ),
          const SizedBox(height: 12),
          _MoreMenuGroup(
            children: [
              _MoreMenuTile(
                icon: Icons.tune_rounded,
                title: 'Preferences',
                subtitle: 'Customize your app experience',
                accent: AppColors.mauve,
                onTap: () => _showComingSoon(context, 'Preferences'),
              ),
              _MoreMenuTile(
                icon: Icons.bookmark_outline_rounded,
                title: 'My bookmarks',
                subtitle: 'Continue with your saved anime and manga',
                accent: AppColors.peach,
                onTap: () => context.goNamed('bookmarks'),
              ),
            ],
          ),
          const SizedBox(height: 26),
          const _MoreSectionTitle(
            title: 'General',
            subtitle: 'App settings and information',
          ),
          const SizedBox(height: 12),
          _MoreMenuGroup(
            children: [
              _MoreMenuTile(
                icon: Icons.settings_outlined,
                title: 'Settings',
                subtitle: 'Manage app preferences',
                accent: AppColors.blue,
                onTap: () => _showComingSoon(context, 'Settings'),
              ),
              _MoreMenuTile(
                icon: Icons.info_outline_rounded,
                title: 'About KyouNime',
                subtitle: 'Version, credits and licenses',
                accent: AppColors.teal,
                onTap: () => _showAbout(context),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 26),
          const _MoreSectionTitle(
            title: 'Support',
            subtitle: 'Stay connected with the project',
          ),
          const SizedBox(height: 12),
          _MoreMenuGroup(
            children: [
              _MoreMenuTile(
                icon: Icons.help_outline_rounded,
                title: 'Help & support',
                subtitle: 'Get help with using KyouNime',
                accent: AppColors.yellow,
                onTap: () => _showComingSoon(context, 'Help & support'),
              ),
              _MoreMenuTile(
                icon: Icons.people_outline_rounded,
                title: 'Community',
                subtitle: 'Connect with other KyouNime users',
                accent: AppColors.pink,
                onTap: () => _showComingSoon(context, 'Community'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              'Made for anime & manga lovers',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.overlay1,
                    letterSpacing: 0.3,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'KyouNime',
      applicationVersion: '1.0.0',
      applicationIcon: const _KyouNimeMark(size: 48),
      applicationLegalese: 'A community-driven anime and manga experience.',
      children: const [
        SizedBox(height: 12),
        Text(
          'KyouNime brings anime and manga sources together through its '
          'extension system. Install extensions to explore content from '
          'different providers.',
        ),
      ],
    );
  }

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature is not available yet.')),
      );
  }
}

class _MoreProfileCard extends StatelessWidget {
  const _MoreProfileCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const _KyouNimeMark(size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KyouNime',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your personal anime space',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.subtext0,
                      ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 15,
            color: AppColors.overlay1,
          ),
        ],
      ),
    );
  }
}

class _KyouNimeMark extends StatelessWidget {
  const _KyouNimeMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.mauve.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        size: size * 0.52,
        color: AppColors.mauve,
      ),
    );
  }
}

class _MoreSectionTitle extends StatelessWidget {
  const _MoreSectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.subtext0,
              ),
        ),
      ],
    );
  }
}

class _MoreMenuGroup extends StatelessWidget {
  const _MoreMenuGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(children: children),
    );
  }
}

class _MoreMenuTile extends StatelessWidget {
  const _MoreMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 19, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.subtext0,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.overlay1,
                  size: 21,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Padding(
            padding: EdgeInsets.only(left: 64),
            child: Divider(height: 1, thickness: 1, color: AppColors.base),
          ),
      ],
    );
  }
}
