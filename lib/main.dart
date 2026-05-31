import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:kyounime/core/repository/isar_repository.dart";
import "package:kyounime/core/repository/settings_repository.dart";
import "package:kyounime/core/router/router.dart";
import "package:kyounime/core/services/app_directory.dart";
import "package:kyounime/core/services/locator.dart";
import "package:kyounime/core/styles/theme.dart";
import "package:kyounime/features/more/pages/settings/state/theme_cubit.dart";
import 'package:fvp/fvp.dart' as fvp;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  PaintingBinding.instance.imageCache.maximumSize = 1000;

  PaintingBinding.instance.imageCache.maximumSizeBytes = 1024 * 1024 * 500;

  await initLocator();

  await AppDirectory.init();

  await IsarRepository.init();

  fvp.registerWith(
    options: {
      'platforms': ['android', 'linux'],
    },
  );

  final settingsRepository = SettingsRepository(IsarRepository.isar);
  final initialTheme = await settingsRepository.getTheme();

  runApp(
    RootApp(settingsRepository: settingsRepository, initialTheme: initialTheme),
  );
}

class RootApp extends StatelessWidget {
  final ThemeMode initialTheme;
  final SettingsRepository settingsRepository;

  const RootApp({
    super.key,
    required this.initialTheme,
    required this.settingsRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(
          create: (_) => ThemeCubit(settingsRepository, initialTheme),
        ),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, state) {
          return MaterialApp.router(
            title: "Kyounime",
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: state,
            routerConfig: appRouter,
          );
        },
      ),
    );
  }
}
