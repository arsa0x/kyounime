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
          const _MoreHeader(),
          const SizedBox(height: 28),
          const _SectionHeading(
            title: 'Your library',
            subtitle: 'Pick up where you left off',
          ),
          const SizedBox(height: 12),
          _MenuGroup(
            children: [
              _MenuTile(
                icon: Icons.bookmark_outline_rounded,
                title: 'Bookmarks',
                subtitle: 'Your saved anime and manga',
                accent: AppColors.peach,
                onTap: () => context.goNamed('bookmarks'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 26),
          const _SectionHeading(
            title: 'Application',
            subtitle: 'Preferences and app information',
          ),
          const SizedBox(height: 12),
          _MenuGroup(
            children: [
              _MenuTile(
                icon: Icons.tune_rounded,
                title: 'Settings',
                subtitle: 'Appearance and application preferences',
                accent: AppColors.mauve,
                onTap: () => context.pushNamed('settings'),
              ),
              _MenuTile(
                icon: Icons.extension_outlined,
                title: 'Extensions',
                subtitle: 'Manage installed sources and discover new ones',
                accent: AppColors.blue,
                onTap: () => context.goNamed('extensions'),
              ),
              _MenuTile(
                icon: Icons.info_outline_rounded,
                title: 'About KyouNime',
                subtitle: 'Version and application information',
                accent: AppColors.teal,
                onTap: () => _showAbout(context),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              'Made for anime & manga lovers',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: AppColors.overlay1, letterSpacing: 0.3),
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
      applicationVersion: '0.7.0',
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
}

class _MoreHeader extends StatelessWidget {
  const _MoreHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surface0),
      ),
      child: Row(
        children: [
          const _KyouNimeMark(size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'KyouNime',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your personal anime space',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.subtext0),
                ),
              ],
            ),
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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.subtext0),
        ),
      ],
    );
  }
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surface0),
      ),
      child: Column(children: children),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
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
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: AppColors.subtext0),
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
