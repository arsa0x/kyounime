import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/app/theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import './router.dart';

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      routerConfig: router,
      themeMode: ThemeMode.dark,
      theme: lightTheme,
      darkTheme: darkTheme,
    );
  }
}

class App extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  const App({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          const [
            "Kyounime",
            "Extension",
            "Anime",
            "Manga",
            "Profile",
          ][navigationShell.currentIndex],
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        ),
      ),
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Color(0xff1a2530).withValues(alpha: 0.4),
              width: 1.0,
            ),
          ),
        ),
        child: BottomNavigationBar(
          onTap: (int index) {
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          type: BottomNavigationBarType.fixed,
          // showUnselectedLabels: false,
          // showSelectedLabels: false,
          selectedLabelStyle: TextStyle(height: 1.5),
          currentIndex: navigationShell.currentIndex,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(LucideIcons.house),
              label: "Home",
            ),
            BottomNavigationBarItem(
              icon: Icon(LucideIcons.blocks),
              label: "Extension",
            ),
            BottomNavigationBarItem(
              icon: Icon(LucideIcons.clapperboard),
              label: "Anime",
            ),
            BottomNavigationBarItem(
              icon: Icon(LucideIcons.bookOpen),
              label: "Manga",
            ),
            BottomNavigationBarItem(
              icon: Icon(LucideIcons.userRound),
              label: "Profile",
            ),
          ],
        ),
      ),
    );
  }
}
