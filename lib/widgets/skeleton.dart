import 'package:flutter/material.dart';

Widget skeleton({
  double? width,
  double? height,
  double rounded = 0,
  Color? color,
}) {
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(rounded),
      color: color,
    ),
  );
}
