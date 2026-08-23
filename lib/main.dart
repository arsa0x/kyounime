import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:kyounime/router.dart";

void main() async {
  runApp(const ProviderScope(child: Root()));
}

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(title: "Kyounime", routerConfig: router);
  }
}
