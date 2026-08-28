import 'package:go_router/go_router.dart';
import 'package:kyounime/app.dart';
import 'package:kyounime/presentations/bookmark/bookmark_page.dart';
import 'package:kyounime/presentations/downloads/downloads_page.dart';
import 'package:kyounime/presentations/explore/explore_page.dart';
import 'package:kyounime/presentations/home/home_page.dart';
import 'package:kyounime/presentations/user/user_page.dart';

final router = GoRouter(
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return KyounimeApp(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomePage(),
            ),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/explore',
              builder: (context, state) => const ExplorePage(),
            ),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/bookmark',
              builder: (context, state) => const BookmarkPage(),
            ),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/downloads',
              builder: (context, state) => const DownloadsPage(),
            ),
          ],
        ),

        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const UserPage(),
            ),
          ],
        ),
      ],
    ),
  ],
);
