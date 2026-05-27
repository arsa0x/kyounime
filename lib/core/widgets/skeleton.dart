import 'package:flutter/material.dart';
import 'package:kyounime/core/styles/colors.dart';

class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.child,
    this.radius = 14.0,
    this.color,
    required this.height,
    required this.width,
  });
  final double height;
  final double width;
  final Widget? child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color:
            color ??
            adaptiveColor(
              context,
              dark: AppColors.darkSkeleton,
              light: AppColors.lightSkeleton,
            ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
}
