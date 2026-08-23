import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class KyounimeApp extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const KyounimeApp({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kyounime')),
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
        currentIndex: navigationShell.currentIndex,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: "Explore"),
          BottomNavigationBarItem(icon: Icon(Icons.bookmark), label: "Save"),
          BottomNavigationBarItem(
            icon: Icon(Icons.download),
            label: "Download",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.verified_user),
            label: "More",
          ),
        ],
      ),
    );
  }
}
