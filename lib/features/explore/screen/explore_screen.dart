import 'package:flutter/material.dart';
import 'package:kyounime/core/widgets/skeleton.dart';

class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Center(child: Skeleton(height: 120, width: 120));
  }
}
