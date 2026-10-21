import 'package:flutter/material.dart';
import 'package:kyounime/app/locator.dart';
import 'package:kyounime/plugins/models.dart';
import 'package:kyounime/plugins/plugin_manager.dart';

class HomePage extends StatefulWidget {
  const new({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final pluginManager = locator<PluginManager>();

  List<InstalledPlugin> _plugins = const [];
  List<CatalogItem> _items = const [];

  @override
  void initState() {
    super.initState();
  }

  Future<void> init() async {
    final disc = await pluginManager.discoverPlugins();
  }

  @override
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}
