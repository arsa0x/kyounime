import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class KyounimeApp extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const KyounimeApp({super.key, required this.navigationShell});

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
            icon: Icon(LucideIcons.house400),
            label: "Home",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.compass400),
            label: "Explore",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.bookmark400),
            label: "Bookmark",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.download400),
            label: "Downloads",
          ),
          BottomNavigationBarItem(
            icon: Icon(LucideIcons.user400),
            label: "Profile",
          ),
        ],
      ),
    );
  }
}
