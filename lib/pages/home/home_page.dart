import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('KyouNime')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Discover', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Explore anime and manga from your installed sources.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 28),
          Text('Anime', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          const _DiscoveryPlaceholder(
            icon: Icons.movie_outlined,
            title: 'Anime discovery',
            description: 'Anime recommendations and updates will appear here.',
          ),
          const SizedBox(height: 24),
          Text('Manga', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          const _DiscoveryPlaceholder(
            icon: Icons.menu_book_outlined,
            title: 'Manga discovery',
            description: 'Discover manga from the sources you install.',
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => context.go('/extensions'),
            icon: const Icon(Icons.extension_outlined),
            label: const Text('Manage extensions'),
          ),
        ],
      ),
    );
  }
}

class _DiscoveryPlaceholder extends StatelessWidget {
  const _DiscoveryPlaceholder({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 28),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(description, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
