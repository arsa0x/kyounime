import 'package:kyounime/shared/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text(
            'Appearance',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Application appearance preferences.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.overlay1,
                ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.mantle,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.surface1, width: 1),
            ),
            child: const ListTile(
              leading: Icon(
                Icons.dark_mode_outlined,
                color: AppColors.subtext0,
              ),
              title: Text('Theme'),
              subtitle: Text('Dark'),
              trailing: Icon(
                Icons.check_rounded,
                color: AppColors.overlay1,
                size: 20,
              ),
              dense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Dark is currently the only available theme.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.overlay1,
                ),
          ),
        ],
      ),
    );
  }
}
