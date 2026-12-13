import 'dart:async';

import 'package:kyounime/features/manga/manga_controller.dart';
import 'package:kyounime/features/manga/carousel_section.dart';
import 'package:kyounime/features/manga/content_section.dart';
import 'package:material_ui/material_ui.dart';

class MangaPage extends StatefulWidget {
  const MangaPage({super.key});

  @override
  State<MangaPage> createState() => _MangaPageState();
}

class _MangaPageState extends State<MangaPage> {
  late final MangaController controller;

  @override
  void initState() {
    super.initState();

    controller = MangaController();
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
