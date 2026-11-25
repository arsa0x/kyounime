import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'home_controller.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final HomeController controller;

  @override
  void initState() {
    super.initState();
    controller = HomeController();
    unawaited(controller.load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('KyouNime')),
      body: SignalBuilder(
        builder: (context) {
          final kind = controller.contentKind.value;
          final extensions = controller.visibleExtensions;
          final error = controller.error.value;

          return RefreshIndicator(
            onRefresh: controller.load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                Text(
                  'Discover',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                const Text('Choose an installed source to browse its catalog.'),
                const SizedBox(height: 20),
                SegmentedButton<rust.ContentKind>(
                  segments: const [
                    ButtonSegment(
                      value: rust.ContentKind.anime,
                      label: Text('Anime'),
                      icon: Icon(Icons.movie_outlined),
                    ),
                    ButtonSegment(
                      value: rust.ContentKind.manga,
                      label: Text('Manga'),
                      icon: Icon(Icons.menu_book_outlined),
                    ),
                  ],
                  selected: {kind},
                  onSelectionChanged: (selection) =>
                      controller.selectContentKind(selection.first),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sources (${extensions.length})',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      onPressed: controller.load,
                      tooltip: 'Refresh sources',
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (controller.isLoading.value &&
                    controller.extensions.value.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (error != null)
                  _HomeMessage(
                    icon: Icons.error_outline,
                    message: error.toString(),
                    action: TextButton(
                      onPressed: controller.load,
                      child: const Text('Retry'),
                    ),
                  )
                else if (extensions.isEmpty)
                  _HomeMessage(
                    icon: Icons.extension_outlined,
                    message:
                        'No ${kind.name} sources installed yet. Install an extension to start browsing.',
                    action: TextButton(
                      onPressed: () => context.go('/extensions'),
                      child: const Text('Manage extensions'),
                    ),
                  )
                else
                  for (final extension in extensions)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(
                            kind == rust.ContentKind.anime
                                ? Icons.movie_outlined
                                : Icons.menu_book_outlined,
                          ),
                        ),
                        title: Text(extension.name),
                        subtitle: Text(
                          'v${extension.version} · ${extension.capabilities.map((item) => item.name).join(', ')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.pushNamed(
                          'content-source',
                          pathParameters: {'extensionId': extension.id},
                          queryParameters: {'kind': kind.name},
                        ),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HomeMessage extends StatelessWidget {
  const _HomeMessage({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(icon, size: 30),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          ?action,
        ],
      ),
    ),
  );
}
