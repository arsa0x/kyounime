import 'package:go_router/go_router.dart';
import 'package:kyounime/core/preferences/app_preferences.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';
import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesController.instance.preferences;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ValueListenableBuilder<AppPreferences>(
        valueListenable: preferences,
        builder: (context, value, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _sectionTitle(context, 'Appearance'),
            const SizedBox(height: 8),
            _SettingsGroup(
              children: const [
                ListTile(
                  leading: Icon(Icons.dark_mode_outlined, color: AppColors.subtext0),
                  title: Text('Theme'),
                  subtitle: Text('Dark'),
                  trailing: Icon(Icons.check_rounded, color: AppColors.overlay1, size: 20),
                  dense: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Dark is currently the only available theme.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.overlay1),
            ),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Player'),
            const SizedBox(height: 8),
            _SettingsGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.speed_rounded, color: AppColors.subtext0),
                  title: const Text('Default playback speed'),
                  subtitle: const Text('Applied when a video starts'),
                  trailing: DropdownButton<double>(
                    value: value.playbackSpeed,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final speed in AppPreferences.playbackSpeeds)
                        DropdownMenuItem(
                          value: speed,
                          child: Text(speed == 1 ? '1x' : '${speed}x'),
                        ),
                    ],
                    onChanged: (speed) {
                      if (speed != null) {
                        AppPreferencesController.instance.setPlaybackSpeed(speed);
                      }
                    },
                  ),
                  dense: true,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Reader'),
            const SizedBox(height: 8),
            _SettingsGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.space_bar_outlined, color: AppColors.subtext0),
                  title: const Text('Page spacing'),
                  subtitle: const Text('Space between manga pages'),
                  trailing: DropdownButton<ReaderPageSpacing>(
                    value: value.readerPageSpacing,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final spacing in ReaderPageSpacing.values)
                        DropdownMenuItem(
                          value: spacing,
                          child: Text(spacing.label),
                        ),
                    ],
                    onChanged: (spacing) {
                      if (spacing != null) {
                        AppPreferencesController.instance.setReaderPageSpacing(spacing);
                      }
                    },
                  ),
                  dense: true,
                ),
              ],
            ),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Storage'),
            const SizedBox(height: 8),
            _SettingsGroup(
              children: [
                ListTile(
                  leading: const Icon(Icons.storage_outlined, color: AppColors.subtext0),
                  title: const Text('Storage usage'),
                  subtitle: const Text('View usage and manage temporary cache'),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.overlay1),
                  dense: true,
                  onTap: () => context.pushNamed('storage'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Text(
    title,
    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
  );
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.mantle,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(children: children),
  );
}
