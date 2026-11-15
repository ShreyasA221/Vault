import 'app/vault_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final window = WindowManager.instance.getCurrent()!;

  window.title = 'Vault';
  window.titleBarStyle = TitleBarStyle.hidden;
  window.isFullScreen = true;
  window.show();
  window.focus();
  
  runApp(ProviderScope(child: VaultApp()));
}
