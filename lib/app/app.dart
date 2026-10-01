import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class App extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const App({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        onTap: (int index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        type: BottomNavigationBarType.fixed,
        showUnselectedLabels: false,
        showSelectedLabels: false,
        currentIndex: navigationShell.currentIndex,
        selectedItemColor: colorScheme.primary,
        backgroundColor: colorScheme.surface,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.bookOpen300),
            activeIcon: Icon(LucideIcons.bookOpen400),
            label: "Manga",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.clapperboard300),
            activeIcon: Icon(LucideIcons.clapperboard400),
            label: "Anime",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.house300),
            activeIcon: Icon(LucideIcons.house400),
            label: "Home",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.bookmark300),
            activeIcon: Icon(LucideIcons.bookmark400),
            label: "Bookmark",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.user300),
            activeIcon: Icon(LucideIcons.user400),
            label: "Profile",
          ),
        ],
      ),
    );
  }
}
