import 'package:material_ui/material_ui.dart';

/// The Askolar look on the phone, matching the website: warm off-white paper with white cards, a forest green for what you
/// can tap, gold for the main action, clay red only for what needs attention, and a deep green-black night theme.
const kForest = Color(0xFF0F5A3D), kNight = Color(0xFF0C2A1F), kGold = Color(0xFFE5A62B), kClay = Color(0xFFB8432E);

/// The serif used for headings (a Latin subset; Amharic headings fall back to the phone's own Ethiopic font).
const kSerif = 'Literata';

ThemeData askolarTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final page = dark ? const Color(0xFF0C1310) : const Color(0xFFF7F6F1);
  final card = dark ? const Color(0xFF151F1A) : Colors.white;
  final soft = dark ? const Color(0xFF1C2822) : const Color(0xFFEEEDE6);
  final line = dark ? const Color(0xFF243229) : const Color(0xFFE2E1D8);
  final ink = dark ? const Color(0xFFE8EEE9) : const Color(0xFF15231C);
  final cs = ColorScheme.fromSeed(seedColor: kForest, brightness: b).copyWith(
    primary: dark ? const Color(0xFF62C79A) : kForest,
    onPrimary: dark ? const Color(0xFF06150E) : Colors.white,
    primaryContainer: dark ? const Color(0xFF1B3A2C) : const Color(0xFFDCEDE3),
    onPrimaryContainer: dark ? const Color(0xFFB8E9D1) : const Color(0xFF0B3D2A),
    secondary: kGold,
    onSecondary: const Color(0xFF241A02),
    secondaryContainer: dark ? const Color(0xFF3D3014) : const Color(0xFFFBEBC8),
    onSecondaryContainer: dark ? const Color(0xFFFFE3A3) : const Color(0xFF3D2C00),
    tertiary: dark ? const Color(0xFFF0907A) : kClay,
    onTertiary: dark ? const Color(0xFF2A0A03) : Colors.white,
    surface: page,
    onSurface: ink,
    onSurfaceVariant: dark ? const Color(0xFFA2B1A8) : const Color(0xFF55645B),
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    outline: dark ? const Color(0xFF6F8076) : const Color(0xFF8A968F),
    outlineVariant: line,
  );
  const serif = TextStyle(fontFamily: kSerif, fontWeight: FontWeight.w600);
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: page,
    textTheme: const TextTheme(headlineLarge: serif, headlineMedium: serif, headlineSmall: serif, titleLarge: serif),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: kSerif, fontWeight: FontWeight.w600, fontSize: 20, color: ink),
    ),
    cardTheme: CardThemeData(color: card, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: line))),
    dividerTheme: DividerThemeData(color: line),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: cs.primaryContainer,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? cs.onPrimaryContainer : cs.onSurfaceVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: const Color(0xFF241A02), minimumSize: const Size(48, 48), shape: rounded)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44), shape: rounded, side: BorderSide(color: line))),
    chipTheme: ChipThemeData(backgroundColor: card, side: BorderSide(color: line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20)))),
    dialogTheme: DialogThemeData(backgroundColor: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: line)),
    ),
  );
}
