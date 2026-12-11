import 'dart:async';

import 'package:kyounime/features/anime/anime_controller.dart';
import 'package:kyounime/features/anime/content_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

class AnimePage extends StatefulWidget {
  const AnimePage({super.key});

  @override
  State<AnimePage> createState() => _AnimePageState();
}

class _AnimePageState extends State<AnimePage> {
  late final AnimeController controller;

  @override
  void initState() {
    super.initState();

    controller = AnimeController();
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
      body: SignalBuilder(
        builder: (context) {
          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: SingleChildScrollView(
              child: Column(
                spacing: 18,
                children: [
                  ContentSection(controller: controller.ongoing),
                  ContentSection(controller: controller.complete),
                  ContentSection(controller: controller.upcoming),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
