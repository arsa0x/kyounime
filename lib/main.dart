import 'package:flutter/widgets.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:kyounime/app/app.dart';
import 'package:kyounime/core/extensions/extension_service.dart';
import 'package:kyounime/core/preferences/app_preferences_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  fvp.registerWith();

  try {
    await ExtensionService.instance.initialize();
  } catch (error, stackTrace) {
    debugPrint('Failed to initialize the extension system: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  if (ExtensionService.instance.isInitialized) {
    try {
      await AppPreferencesController.instance.initialize();
    } catch (error, stackTrace) {
      debugPrint('Failed to load application preferences: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  runApp(const KyouNimeApp());
}
