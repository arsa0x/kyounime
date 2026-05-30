import 'package:flutter/material.dart';

class Layout extends StatelessWidget {
  const Layout({super.key, required this.child, this.withPadding = true});

  final Widget child;
  final bool withPadding;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: withPadding ? 18 : 0),
        child: child,
      ),
    );
  }
}
