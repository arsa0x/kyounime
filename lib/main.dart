import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:kyounime/core/router/router_cubit.dart";
import "package:kyounime/core/styles/theme.dart";
import "package:kyounime/core/widgets/bottom_navbar.dart";
import "package:kyounime/features/bookmark/screens/bookmark_screen.dart";
import "package:kyounime/features/home/screens/home_screen.dart";
import "package:kyounime/features/settings/screens/settings_screen.dart";
import "package:kyounime/features/explore/screens/explore_screen.dart";
import "package:kyounime/features/download/screens/download_screen.dart";
import "package:kyounime/features/settings/state/theme_cubit.dart";

void main() {
  runApp(RootApp());
}

class RootApp extends StatelessWidget {
  const RootApp({super.key});

  @override
  Widget build(BuildContext context) {
    const List<Widget> screens = [
      HomeScreen(),
      ExploreScreen(),
      BookmarkScreen(),
      DownloadScreen(),
      SettingsScreen(),
    ];

    return MultiBlocProvider(
      providers: [
        BlocProvider<RouterCubit>(create: (_) => RouterCubit()),
        BlocProvider<ThemeCubit>(create: (_) => ThemeCubit()),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, state) {
          return MaterialApp(
            title: "Kyounime",
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: state,
            home: BlocBuilder<RouterCubit, int>(
              builder: (context, state) {
                return Scaffold(
                  body: IndexedStack(index: state, children: screens),
                  bottomNavigationBar: BottomNavbar(state: state),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
