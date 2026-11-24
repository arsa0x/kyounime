import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? initializationError;
  int? installedExtensionCount;

  try {
    await ExtensionService.instance.initialize();
    installedExtensionCount = ExtensionService.instance.listExtensions().length;
  } catch (error, stackTrace) {
    initializationError = error;
    debugPrint('Failed to initialize the extension system: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(
    MyApp(
      initializationError: initializationError,
      installedExtensionCount: installedExtensionCount,
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.initializationError,
    this.installedExtensionCount,
  });

  final Object? initializationError;
  final int? installedExtensionCount;

  @override
  Widget build(BuildContext context) {
    final error = initializationError;

    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('KyouNime')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: error == null
                ? Text(
                    'Rust extension core initialized\n'
                    'Installed extensions: ${installedExtensionCount ?? 0}',
                    textAlign: TextAlign.center,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Failed to initialize the extension core'),
                      const SizedBox(height: 12),
                      Text(error.toString(), textAlign: TextAlign.center),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
