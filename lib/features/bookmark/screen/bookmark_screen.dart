import 'package:flutter/material.dart';
import 'package:kyounime/core/services/app_directory.dart';

class BookmarkScreen extends StatelessWidget {
  const BookmarkScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Center(child: Text(AppDirectory.root.path));
  }
}
