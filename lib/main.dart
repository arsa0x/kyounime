import "package:flutter/material.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:kyounime/core/router/router.dart";
import "package:kyounime/core/styles/theme.dart";
import "package:kyounime/features/settings/state/theme_cubit.dart";

void main() {
  runApp(RootApp());
}

class RootApp extends StatelessWidget {
  const RootApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [BlocProvider<ThemeCubit>(create: (_) => ThemeCubit())],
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

// class RootApp extends StatelessWidget {
//   const RootApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     const List<Widget> screens = [
//       HomeScreen(),
//       ExploreScreen(),
//       BookmarkScreen(),
//       DownloadScreen(),
//       SettingsScreen(),
//     ];

//     return MultiBlocProvider(
//       providers: [
//         BlocProvider<RouterCubit>(create: (_) => RouterCubit()),
//         BlocProvider<ThemeCubit>(create: (_) => ThemeCubit()),
//       ],
//       child: BlocBuilder<ThemeCubit, ThemeMode>(
//         builder: (context, state) {
//           return MaterialApp(
//             title: "Kyounime",
//             debugShowCheckedModeBanner: false,
//             theme: AppTheme.lightTheme,
//             darkTheme: AppTheme.darkTheme,
//             themeMode: state,
//             home: BlocBuilder<RouterCubit, int>(
//               builder: (context, state) {
//                 return Scaffold(
//                   body: IndexedStack(index: state, children: screens),
//                   bottomNavigationBar: BottomNavbar(state: state),
//                 );
//               },
//             ),
//           );
//         },
//       ),
//     );
//   }
// }
