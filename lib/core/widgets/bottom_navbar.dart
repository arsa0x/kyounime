import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class BottomNavbar extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const BottomNavbar({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: navigationShell.currentIndex,
      onTap: (int index) {
        navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        );
      },
      type: BottomNavigationBarType.fixed,
      // showSelectedLabels: false,
      showUnselectedLabels: false,
      items: const [
        BottomNavigationBarItem(icon: Icon(LucideIcons.home), label: "Home"),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.compass),
          label: "Explore",
        ),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.bookmark),
          label: "Save",
        ),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.download),
          label: "Download",
        ),
        BottomNavigationBarItem(
          icon: Icon(LucideIcons.moreHorizontal),
          label: "More",
        ),
      ],
    );
  }
}
