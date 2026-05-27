import 'package:flutter/material.dart';
import 'package:kyounime_scraper/core/models/anime_item.dart';

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.item});

  final AnimeItem item;

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(), body: Text(item.title));
  }
}
