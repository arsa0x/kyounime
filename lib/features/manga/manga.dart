import 'package:flutter/material.dart';

class Manga extends StatelessWidget {
  const Manga({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text("WIP\n(Work in Progress)", textAlign: TextAlign.center),
      ),
    );
  }
}
