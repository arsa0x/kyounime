import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class App extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const App({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return navigationShell;
  }
}
