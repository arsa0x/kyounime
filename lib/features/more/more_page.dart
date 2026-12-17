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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const _SectionLabel('Library'),
          const SizedBox(height: 8),
          _MenuGroup(
            children: [
              _MenuTile(
                icon: Icons.bookmark_outline_rounded,
                title: 'Bookmarks',
                subtitle: 'Saved anime and manga',
                onTap: () => context.goNamed('bookmarks'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _SectionLabel('Application'),
          const SizedBox(height: 8),
          _MenuGroup(
            children: [
              _MenuTile(
                icon: Icons.tune_rounded,
                title: 'Settings',
                subtitle: 'Appearance and app preferences',
                onTap: () => context.pushNamed('settings'),
              ),
              _MenuTile(
                icon: Icons.extension_outlined,
                title: 'Extensions',
                subtitle: 'Manage installed extensions',
                onTap: () => context.goNamed('extensions'),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const _SectionLabel('About'),
          const SizedBox(height: 8),
          _MenuGroup(
            children: [
              _MenuTile(
                icon: Icons.info_outline_rounded,
                title: 'About KyouNime',
                subtitle: 'Application information',
                onTap: () => _showAbout(context),
                showDivider: false,
              ),
            ],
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
      applicationLegalese: 'A community-driven anime and manga experience.',
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.overlay1,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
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
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.surface1, width: 1),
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
    required this.onTap,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 21, color: AppColors.subtext0),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.overlay1,
                            ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.overlay1,
                ),
              ],
            ),
          ),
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
}
