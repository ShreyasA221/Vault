import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in `main()` with an already loaded instance.
///
/// Reading preferences before the first frame is what stops the window from
/// painting in the light theme and then snapping to the saved one.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw StateError(
    'sharedPreferencesProvider must be overridden in ProviderScope',
  );
});

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _key = 'theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);

    return _parse(saved);
  }

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;

    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }

  static ThemeMode _parse(String? value) {
    if (value == null) return ThemeMode.light;

    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.light,
    );
  }
}
