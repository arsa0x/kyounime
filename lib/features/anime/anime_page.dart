import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kyounime/features/content/controllers/content_controller.dart';
import 'package:kyounime/features/content/models/section_entry.dart';
import 'package:kyounime/features/content/widgets/content_search_controls.dart';
import 'package:kyounime/features/content/widgets/content_search_results.dart';
import 'package:kyounime/features/content/widgets/content_section.dart';
import 'package:kyounime/features/content/widgets/featured_carousel.dart';
import 'package:kyounime/shared/widgets/content_page_components.dart';
import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class AnimePage extends StatefulWidget {
  const AnimePage({super.key});

  @override
  State<AnimePage> createState() => _AnimePageState();
}

class _AnimePageState extends State<AnimePage> {
  late final ContentController controller;

  @override
  void initState() {
    super.initState();
    controller = ContentController(contentKind: rust.ContentKind.anime);
    unawaited(controller.initialize());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _openDetails(BuildContext context, SectionEntry entry) {
    context.pushNamed(
      'content-details',
      pathParameters: {
        'extensionId': entry.extension.id,
        'contentId': entry.content.id,
      },
      queryParameters: {'kind': rust.ContentKind.anime.name},
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Anime')),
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
                    return ContentSearchResults(
                      controller: controller.search,
                      onResultTap: _openDetails,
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
