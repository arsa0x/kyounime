import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Widget sectionHeader(String title) {
  return Padding(
    padding: EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        IconButton(
          icon: Icon(LucideIcons.chevronRight),
          onPressed: () {},
          iconSize: 18,
        ),
      ],
    ),
  );
}
