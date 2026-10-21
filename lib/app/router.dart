import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:kyounime/features/home_page.dart';
import 'package:kyounime/features/plugin_page.dart';

import 'app.dart';

/// Canonical paths used by the application router and navigation call sites.
abstract final class AppRouter {
  static const home = '/home';
  static const plugin = '/plugin';
}

final router = GoRouter(
  initialLocation: AppRouter.home,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return App(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.home,
              builder: (context, state) => const HomePage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRouter.plugin,
              builder: (context, state) => const PluginPage(),
            ),
          ],
        ),
      ],
    ),
  ],
  errorBuilder: (context, state) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            state.error?.toString() ?? 'The requested page could not be found.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  },
);
