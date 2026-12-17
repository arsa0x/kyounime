import 'dart:async';

import 'package:kyounime/features/content/controllers/content_controller.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:kyounime/features/content/widgets/featured_carousel.dart';
import 'package:kyounime/features/content/widgets/content_section.dart';
import 'package:kyounime/features/content/widgets/content_search_controls.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class MangaPage extends StatefulWidget {
  const MangaPage({super.key});

  @override
  State<MangaPage> createState() => _MangaPageState();
}

class _MangaPageState extends State<MangaPage> {
  late final ContentController controller;

  @override
  void initState() {
    super.initState();

    controller = ContentController(contentKind: rust.ContentKind.manga);
    unawaited(controller.initialize());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manga')),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            spacing: 18,
            children: [
              ContentSearchControls(controller: controller.search),
              SignalBuilder(
                builder: (context) {
                  if (controller.search.isSearchActive.value) {
                    return const ContentEmptyState(
                      icon: Icons.search,
                      title: 'Search submitted',
                      message:
                          'Search results will appear here in the next step.',
                    );
                  }

                  return Column(
                    spacing: 18,
                    children: [
                      CarouselSection(controller: controller.trending),
                      ContentSection(controller: controller.ongoing),
                      ContentSection(controller: controller.complete),
                      CarouselSection(controller: controller.upcoming),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
