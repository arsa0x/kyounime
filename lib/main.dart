import 'package:material_ui/material_ui.dart';
import 'package:kyounime/core/extensions/extension_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? initializationError;
  try {
    await ExtensionService.instance.initialize();
  } catch (error, stackTrace) {
    initializationError = error;
    debugPrint('Failed to initialize the extension system: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(MyApp(initializationError: initializationError));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initializationError});

  final Object? initializationError;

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
                ? const Text('Rust extension core initialized')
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
