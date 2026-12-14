import 'dart:async';

import 'package:kyounime/src/rust/api/types.dart' as rust;
import 'package:kyounime/features/content/widgets/featured_carousel.dart';
import 'package:kyounime/features/content/widgets/content_section.dart';
import 'package:kyounime/features/content/controllers/content_controller.dart';
import 'package:material_ui/material_ui.dart';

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
              CarouselSection(controller: controller.trending),
              ContentSection(controller: controller.ongoing),
              ContentSection(controller: controller.complete),
              CarouselSection(controller: controller.upcoming),
            ],
          ),
        ),
      ),
    );
  }
}
