import 'package:flutter/material.dart';

/// Tokens alignés sur `frontend/src/style.css` — même marque, rendu Material.
class SghiTheme {
  SghiTheme._();

  // ——— Clair ———
  static const Color ink = Color(0xFF0F1F1C);
  static const Color inkMuted = Color(0xFF4A5F5A);
  static const Color teal = Color(0xFF0D5C52);
  static const Color tealLight = Color(0xFF14A892);
  static const Color tealSoft = Color(0xFFE6F5F2);
  static const Color cream = Color(0xFFF7F2EB);
  static const Color sand = Color(0xFFECE3D8);
  static const Color border = Color(0xFFD4CBC0);
  static const Color copper = Color(0xFFC4784A);
  static const Color gold = Color(0xFFD4A853);

  // ——— Sombre ———
  static const Color darkBg = Color(0xFF0F1614);
  static const Color darkSurface = Color(0xFF1A2421);
  static const Color darkSand = Color(0xFF1E2A27);
  static const Color darkBorder = Color(0xFF2E3D38);
  static const Color darkInk = Color(0xFFE8EFED);
  static const Color darkInkMuted = Color(0xFF9BAEA8);
  static const Color darkTealSoft = Color(0xFF1A3330);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color inkOf(BuildContext context) => isDark(context) ? darkInk : ink;
  static Color inkMutedOf(BuildContext context) => isDark(context) ? darkInkMuted : inkMuted;
  static Color surfaceOf(BuildContext context) => isDark(context) ? darkSurface : Colors.white;
  static Color sandOf(BuildContext context) => isDark(context) ? darkSand : sand;
  static Color borderOf(BuildContext context) => isDark(context) ? darkBorder : border;
  static Color tealSoftOf(BuildContext context) => isDark(context) ? darkTealSoft : tealSoft;
  static Color creamOf(BuildContext context) => isDark(context) ? darkBg : cream;

  static BoxDecoration cardDecorationFor(BuildContext context) => BoxDecoration(
        color: surfaceOf(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderOf(context)),
        boxShadow: [
          BoxShadow(
            color: (isDark(context) ? Colors.black : ink).withValues(alpha: isDark(context) ? 0.35 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      );

  /// Conservé pour compatibilité — préférer [cardDecorationFor].
  static BoxDecoration cardDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: border),
    boxShadow: [
      BoxShadow(
        color: ink.withValues(alpha: 0.06),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );

  static ThemeData lightTheme(Color primary) => _buildTheme(
        primary: primary,
        brightness: Brightness.light,
        scaffold: cream,
        surface: Colors.white,
        onSurface: ink,
        onSurfaceVariant: inkMuted,
        outline: border,
        card: Colors.white,
      );

  static ThemeData darkTheme(Color primary) => _buildTheme(
        primary: primary,
        brightness: Brightness.dark,
        scaffold: darkBg,
        surface: darkSurface,
        onSurface: darkInk,
        onSurfaceVariant: darkInkMuted,
        outline: darkBorder,
        card: darkSurface,
      );

  static ThemeData _buildTheme({
    required Color primary,
    required Brightness brightness,
    required Color scaffold,
    required Color surface,
    required Color onSurface,
    required Color onSurfaceVariant,
    required Color outline,
    required Color card,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      brightness: brightness,
      surface: surface,
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: scaffold,
      colorScheme: colorScheme,
      cardTheme: CardThemeData(
        color: card,
        elevation: brightness == Brightness.dark ? 2 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: outline),
        ),
      ),
      dividerColor: outline,
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark ? darkSand : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
