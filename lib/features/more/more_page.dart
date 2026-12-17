import 'package:go_router/go_router.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final overview = _ExtensionOverviewData.read();

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const _SectionLabel('Overview'),
          const SizedBox(height: 8),
          _ExtensionOverview(data: overview),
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
                icon: Icons.info_outline_rounded,
                title: 'About KyouNime',
                subtitle: 'Version, project information and licenses',
                onTap: () => _showAbout(context),
                showDivider: false,
              ),
            ],
          ),
          const SizedBox(height: 28),
          Center(
            child: Text(
              'KyouNime  •  0.7.0',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.overlay1,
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
      applicationVersion: '0.7.0',
      applicationLegalese: 'A community-driven anime and manga experience.',
      children: const [
        SizedBox(height: 12),
        Text(
          'KyouNime brings anime and manga sources together through its '
          'extension system.',
        ),
      ],
    );
  }
}

class _ExtensionOverviewData {
  const _ExtensionOverviewData({
    required this.isAvailable,
    this.installedCount,
    this.runningCount,
    this.brokenCount,
  });

  final bool isAvailable;
  final int? installedCount;
  final int? runningCount;
  final int? brokenCount;

  factory _ExtensionOverviewData.read() {
    final service = ExtensionService.instance;
    if (!service.isInitialized) {
      return const _ExtensionOverviewData(isAvailable: false);
    }

    try {
      return _ExtensionOverviewData(
        isAvailable: true,
        installedCount: service.listExtensions().length,
        runningCount: service.runningExtensionCount(),
        brokenCount: service.brokenExtensions().length,
      );
    } catch (_) {
      return const _ExtensionOverviewData(isAvailable: false);
    }
  }
}

class _ExtensionOverview extends StatelessWidget {
  const _ExtensionOverview({required this.data});

  final _ExtensionOverviewData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.mantle,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.extension_outlined,
                size: 19,
                color: AppColors.subtext0,
              ),
              const SizedBox(width: 9),
              Text(
                'Extension runtime',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const Spacer(),
              _StatusLabel(isAvailable: data.isAvailable),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _OverviewMetric(
                  value: data.installedCount?.toString() ?? '—',
                  label: 'Installed',
                ),
              ),
              Expanded(
                child: _OverviewMetric(
                  value: data.runningCount?.toString() ?? '—',
                  label: 'Running',
                ),
              ),
              Expanded(
                child: _OverviewMetric(
                  value: data.brokenCount?.toString() ?? '—',
                  label: 'Broken',
                  isWarning: data.brokenCount != null && data.brokenCount! > 0,
                ),
              ),
            ],
          ),
          if (!data.isAvailable) ...[
            const SizedBox(height: 12),
            Text(
              'Extension information is unavailable until the extension '
              'service is initialized.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.overlay1,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.isAvailable});

  final bool isAvailable;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isAvailable ? AppColors.green : AppColors.overlay1,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          isAvailable ? 'Ready' : 'Unavailable',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.subtext0,
              ),
        ),
      ],
    );
  }
}

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.value,
    required this.label,
    this.isWarning = false,
  });

  final String value;
  final String label;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: isWarning ? AppColors.red : null,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.overlay1,
              ),
        ),
      ],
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
