import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:window_manager/window_manager.dart';

import 'app/providers/theme_provider.dart';
import 'app/vault_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Database
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // Preferences
  final preferences = await SharedPreferences.getInstance();

  // Window configuration
  final window = WindowManager.instance.getCurrent()!;

window.title = 'Vault';
window.titleBarStyle = TitleBarStyle.hidden;

window.isMovable = true;
window.isResizable = false;
window.isMaximizable = true;
window.isMinimizable = true;
window.isClosable = true;

  // Keep the initial blank window hidden.
  window.hide();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const VaultApp(),
    ),
  );

  // Display the window after Flutter renders its first frame.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    window.maximize();
    window.show();
    window.focus();
  });
}
