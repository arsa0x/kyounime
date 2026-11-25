import 'package:material_ui/material_ui.dart';

Widget skeleton({
  double? width,
  double? height,
  double rounded = 0,
  Color? color,
  Widget? child,
}) {
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(rounded),
      color: color,
    ),
    child: child,
  );
}
