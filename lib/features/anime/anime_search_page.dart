import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:material_ui/material_ui.dart';

class AnimeSearchPage extends StatefulWidget {
  const AnimeSearchPage({super.key});

  @override
  State<AnimeSearchPage> createState() => _AnimeSearchPageState();
}

class _AnimeSearchPageState extends State<AnimeSearchPage> {
  late final AnimeController controller;
  late final TextEditingController queryController;
  late final Future<void> initialization;

  // @override
  // void initState() {
  //   super.initState();
  //   controller = AnimeController();
  //   queryController = TextEditingController();
  //   initialization = controller.initialize(loadInitialContent: false);
  // }

  // @override
  //   void dispose() {
  //     queryController.dispose();
  //     super.dispose();
  //   }
  //
  //   Future<void> _search() async {
  //     final query = queryController.text.trim();
  //     if (query.isEmpty) return;
  //     await initialization;
  //     await controller.search(query);
  //   }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search Anime')),
      body: Column(
        children: [
          //           Padding(
          //             padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          //             child: TextField(
          //               controller: queryController,
          //               autofocus: true,
          //               textInputAction: TextInputAction.search,
          //               onSubmitted: (_) => _search(),
          //               decoration: InputDecoration(
          //                 hintText: 'Search anime...',
          //                 prefixIcon: const Icon(Icons.search),
          //                 suffixIcon: IconButton(
          //                   tooltip: 'Search',
          //                   onPressed: _search,
          //                   icon: const Icon(Icons.arrow_forward_rounded),
          //                 ),
          //                 filled: true,
          //                 fillColor: AppColors.mantle,
          //                 border: InputBorder.none,
          //                 enabledBorder: InputBorder.none,
          //                 focusedBorder: InputBorder.none,
          //               ),
          //             ),
          //           ),
          //           Expanded(
          //             child: SignalBuilder(
          //               builder: (context) {
          //                 final items = controller.items.value;
          //                 final isLoading = controller.isLoading.value;
          //                 final error = controller.error.value;
          //                 final searchableSources = controller.animeExtensions
          //                     .where(
          //                       (source) => source.capabilities.contains(
          //                         rust.CapabilityKind.search,
          //                       ),
          //                     )
          //                     .length;
          //
          //                 if (isLoading && items.isEmpty) {
          //                   return const Center(child: CircularProgressIndicator());
          //                 }
          //
          //                 if (controller.searchQuery.value.isEmpty) {
          //                   return _SearchMessage(
          //                     icon: Icons.travel_explore_rounded,
          //                     title: 'Find your next anime',
          //                     message: searchableSources == 0
          //                         ? 'No installed anime source currently supports search.'
          //                         : 'Search across $searchableSources installed anime ${searchableSources == 1 ? 'source' : 'sources'}.',
          //                   );
          //                 }
          //
          //                 if (error != null && items.isEmpty) {
          //                   return _SearchMessage(
          //                     icon: Icons.cloud_off_outlined,
          //                     title: 'Search failed',
          //                     message: error.toString(),
          //                     action: TextButton(
          //                       onPressed: _search,
          //                       child: const Text('Try again'),
          //                     ),
          //                   );
          //                 }
          //
          //                 if (items.isEmpty) {
          //                   return const _SearchMessage(
          //                     icon: Icons.search_off_rounded,
          //                     title: 'No results found',
          //                     message: 'Try another title or a different spelling.',
          //                   );
          //                 }
          //
          //                 return RefreshIndicator(
          //                   onRefresh: _search,
          //                   child: ListView(
          //                     physics: const AlwaysScrollableScrollPhysics(),
          //                     padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          //                     children: [
          //                       Text(
          //                         'Search results',
          //                         style: Theme.of(context).textTheme.titleMedium,
          //                       ),
          //                       const SizedBox(height: 8),
          //                       for (final entry in items)
          //                         ContentTile(
          //                           key: ValueKey(
          //                             '${entry.extension.id}:${entry.content.id}',
          //                           ),
          //                           content: entry.content,
          //                           extensionId: entry.extension.id,
          //                           extensionName: entry.extension.name,
          //                           contentKind: rust.ContentKind.anime,
          //                         ),
          //                       if (isLoading)
          //                         const Padding(
          //                           padding: EdgeInsets.all(16),
          //                           child: Center(
          //                             child: CircularProgressIndicator(strokeWidth: 2),
          //                           ),
          //                         ),
          //                     ],
          //                   ),
          //                 );
          //               },
          //             ),
          //           ),
        ],
      ),
    );
  }
}

// class _SearchMessage extends StatelessWidget {
//   const _SearchMessage({
//     required this.icon,
//     required this.title,
//     required this.message,
//     this.action,
//   });
//
//   final IconData icon;
//   final String title;
//   final String message;
//   final Widget? action;
//
//   @override
//   Widget build(BuildContext context) => Center(
//     child: Padding(
//       padding: const EdgeInsets.all(28),
//       child: Column(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Icon(icon, size: 42, color: AppColors.overlay1),
//           const SizedBox(height: 14),
//           Text(title, style: Theme.of(context).textTheme.titleMedium),
//           const SizedBox(height: 6),
//           Text(
//             message,
//             textAlign: TextAlign.center,
//             style: Theme.of(context).textTheme.bodySmall
//                 ?.copyWith(color: AppColors.subtext0),
//           ),
//           if (action != null) ...[const SizedBox(height: 10), action!],
//         ],
//       ),
//     ),
//   );
// }
