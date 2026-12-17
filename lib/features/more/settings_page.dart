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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            'Application',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Manage how KyouNime looks and behaves.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.subtext0),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.mantle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.surface0),
            ),
            child: ValueListenableBuilder(
              valueListenable: preferences,
              builder: (context, value, _) => Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.mauve.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.dark_mode_outlined,
                      color: AppColors.mauve,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Appearance',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Dark theme',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.subtext0),
                        ),
                      ],
                    ),
                  ),
                  const Text(
                    'Dark',
                    style: TextStyle(
                      color: AppColors.subtext1,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Dark is currently the only supported theme. More appearance '
            'options can be added when their palettes are available.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.overlay1),
          ),
        ],
      ),
    );
  }
}
