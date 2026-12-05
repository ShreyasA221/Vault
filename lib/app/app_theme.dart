import 'package:material_ui/material_ui.dart';

/// Vault: neutral black/grey surfaces with restrained emerald accents.
///
/// Light mode keeps a brighter green. Dark mode uses a muted emerald so
/// accents remain comfortable against charcoal surfaces.
class AppTheme {
  AppTheme._();

  // Accent colors
  static const Color _seed = Color(0xFF00C853);
  static const Color _lightPrimary = Color(0xFF00831F);
  static const Color _darkPrimary = Color(0xFF168A50);
  static const Color _darkSecondary = Color(0xFF55B98A);
  static const Color _darkPrimaryContainer = Color(0xFF263B30);

  // Backgrounds
  static const Color _lightBackground = Color(0xFFF5F5F5);
  static const Color _darkBackground = Color(0xFF121212);

  // Surfaces
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _darkSurface = Color(0xFF1E1E1E);

  // Borders
  static const Color _lightBorder = Color(0xFFE0E0E0);
  static const Color _darkBorder = Color(0xFF383838);

  // Text
  static const Color _lightText = Color(0xFF212121);
  static const Color _darkText = Color(0xFFEAEAEA);

  // Corner radius
  static const double buttonRadius = 8;
  static const double cardRadius = 12;

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final background = isDark ? _darkBackground : _lightBackground;
    final surface = isDark ? _darkSurface : _lightSurface;
    final border = isDark ? _darkBorder : _lightBorder;
    final text = isDark ? _darkText : _lightText;
    final primary = isDark ? _darkPrimary : _lightPrimary;

    // Keep Material surfaces neutral. Green is reserved for accents.
    final colors = ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: brightness,
    ).copyWith(
      primary: primary,
      onPrimary: Colors.white,
      secondary: isDark ? _darkSecondary : const Color(0xFF087A43),
      onSecondary: Colors.white,
      primaryContainer: isDark
          ? _darkPrimaryContainer
          : const Color(0xFFEAEAEA),
      onPrimaryContainer: isDark
          ? const Color(0xFFB8DCC8)
          : text,
      secondaryContainer: isDark
          ? const Color(0xFF292929)
          : const Color(0xFFEAEAEA),
      onSecondaryContainer: text,
      surface: surface,
      onSurface: text,
      surfaceContainerLowest: isDark
          ? const Color(0xFF121212)
          : const Color(0xFFFFFFFF),
      surfaceContainerLow: isDark
          ? const Color(0xFF191919)
          : const Color(0xFFF8F8F8),
      surfaceContainer: isDark
          ? const Color(0xFF222222)
          : const Color(0xFFF0F0F0),
      surfaceContainerHigh: isDark
          ? const Color(0xFF292929)
          : const Color(0xFFEAEAEA),
      surfaceContainerHighest: isDark
          ? const Color(0xFF303030)
          : const Color(0xFFE5E5E5),
      outline: border,
      outlineVariant: border,
    );

    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(buttonRadius),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      fontFamily: 'Segoe UI',

      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        elevation: 0,
        centerTitle: false,
      ),

      dividerTheme: DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),

      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: border),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),

      // Buttons
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          backgroundColor: primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          side: BorderSide(color: border),
          foregroundColor: text,
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          foregroundColor: primary,
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 16,
          ),
        ),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),

      menuButtonTheme: MenuButtonThemeData(
        style: MenuItemButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: border),
        ),
        elevation: 3,
      ),

      // Inputs
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: isDark
            ? const Color(0xFF252525)
            : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(
            color: primary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(color: colors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
          borderSide: BorderSide(
            color: colors.error,
            width: 1.5,
          ),
        ),
        labelStyle: TextStyle(
          fontSize: 13,
          color: colors.onSurfaceVariant,
        ),
        hintStyle: TextStyle(
          fontSize: 13,
          color: colors.onSurfaceVariant,
        ),
      ),

      // Dropdowns
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surface),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: border),
            ),
          ),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(buttonRadius),
        ),
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: TextStyle(
          fontSize: 11,
          color: colors.onInverseSurface,
        ),
      ),
    );
  }
}
