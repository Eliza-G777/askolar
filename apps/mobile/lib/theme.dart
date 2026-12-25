import 'package:material_ui/material_ui.dart';

/// The Askolar look on the phone: deep green, gold and clay red on warm paper, and a deep green-black night theme.
const _green = Color(0xFF0F5A3D), _gold = Color(0xFFE3A72F), _clay = Color(0xFFB5452F);

ThemeData askolarTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final base = ColorScheme.fromSeed(seedColor: _green, brightness: b).copyWith(
    primary: dark ? const Color(0xFF5FC294) : _green,
    onPrimary: dark ? const Color(0xFF06150E) : Colors.white,
    secondary: _gold,
    onSecondary: const Color(0xFF241A02),
    tertiary: _clay,
    surface: dark ? const Color(0xFF0D1712) : const Color(0xFFFBF7EE),
    onSurface: dark ? const Color(0xFFECE8DC) : const Color(0xFF1D2A22),
    surfaceContainerHighest: dark ? const Color(0xFF152A20) : const Color(0xFFF3ECDD),
    outlineVariant: dark ? const Color(0xFF27392E) : const Color(0xFFE4DAC5),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base,
    scaffoldBackgroundColor: base.surface,
    appBarTheme: AppBarTheme(backgroundColor: base.surface, foregroundColor: base.onSurface, elevation: 0, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: base.surfaceContainerHighest,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: base.outlineVariant)),
    ),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: base.surface, indicatorColor: base.primary.withValues(alpha: .16)),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: const Color(0xFF241A02), minimumSize: const Size(48, 48))),
    inputDecorationTheme: InputDecorationTheme(border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
  );
}
