
import '../constants/app_strings.dart';
import 'app_theme.dart';
import '../features/home/vault_home.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/theme_provider.dart';

class VaultApp extends ConsumerWidget  {
  const VaultApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
   final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const VaultHome(),
    );
  }
}