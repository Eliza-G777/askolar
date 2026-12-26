import 'package:material_ui/material_ui.dart';

/// The Askolar look on the phone, matching the website: Classic blue for the big blocks and the words you can tap, gold for
/// the main action and the chosen tab, red only for what needs attention, the flag's green, yellow and red as one thread
/// (see FlagThread), and a soft navy night theme. No pink: alerts sit on apricot.
const kBlue = Color(0xFF1D4ED8), kNavy = Color(0xFF0B1B4D), kInk = Color(0xFF0F172A), kYellow = Color(0xFFF2B705), kRed = Color(0xFFD64535);

/// The product colours of the icon tiles (the website uses the same).
const kLabs = Color(0xFF0B7A75), kLearn = kBlue, kTutors = Color(0xFF0F7A3E), kCompete = Color(0xFFD0342C),
    kSchools = Color(0xFFA35C00), kBooks = Color(0xFF3F4E66);

/// The heading font (Latin; Amharic headings fall back to the phone's own Ethiopic font).
const kDisplay = 'Bricolage';

ThemeData askolarTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final page = dark ? const Color(0xFF0B1120) : const Color(0xFFF5F7FB);
  final card = dark ? const Color(0xFF131D33) : Colors.white;
  final soft = dark ? const Color(0xFF16213A) : const Color(0xFFEDF1F9);
  final line = dark ? const Color(0xFF243049) : const Color(0xFFE1E6EF);
  final ink = dark ? const Color(0xFFE5E9F2) : kInk;
  final cs = ColorScheme.fromSeed(seedColor: kBlue, brightness: b).copyWith(
    primary: dark ? const Color(0xFF9DB8FF) : kBlue,
    onPrimary: dark ? const Color(0xFF0B1120) : Colors.white,
    primaryContainer: dark ? const Color(0xFF12286B) : const Color(0xFFE0E9FF),
    onPrimaryContainer: dark ? const Color(0xFFD8E2FF) : kNavy,
    secondary: kYellow,
    onSecondary: kInk,
    secondaryContainer: dark ? const Color(0xFF3A300C) : const Color(0xFFFFF0C2),
    onSecondaryContainer: dark ? const Color(0xFFFFE08A) : const Color(0xFF4A3600),
    tertiary: dark ? const Color(0xFFFF8F86) : kRed,
    onTertiary: dark ? const Color(0xFF2E0604) : Colors.white,
    tertiaryContainer: dark ? const Color(0xFF3A2010) : const Color(0xFFFFF0DF),
    onTertiaryContainer: dark ? const Color(0xFFFFCFA8) : const Color(0xFF8A2A0C),
    errorContainer: dark ? const Color(0xFF4A1A0C) : const Color(0xFFFFE4CC),
    onErrorContainer: dark ? const Color(0xFFFFD0B8) : const Color(0xFF8A1C0C),
    surface: page,
    onSurface: ink,
    onSurfaceVariant: dark ? const Color(0xFF9AA6BB) : const Color(0xFF526077),
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    outline: dark ? const Color(0xFF6F7C99) : const Color(0xFF8391AC),
    outlineVariant: line,
  );
  const display = TextStyle(fontFamily: kDisplay, fontWeight: FontWeight.w800);
  final control = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));
  final edge = BorderSide(color: line, width: 1.5);
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: page,
    textTheme: const TextTheme(headlineLarge: display, headlineMedium: display, headlineSmall: display, titleLarge: display),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: kDisplay, fontWeight: FontWeight.w800, fontSize: 20, color: ink),
    ),
    cardTheme: CardThemeData(color: card, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: edge)),
    dividerTheme: DividerThemeData(color: line),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: kYellow,
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? kInk : cs.onSurfaceVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk, minimumSize: const Size(48, 44), shape: control, textStyle: const TextStyle(fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 44), shape: control, side: edge)),
    chipTheme: ChipThemeData(backgroundColor: card, side: edge, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14)))),
    dialogTheme: DialogThemeData(backgroundColor: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: edge),
    ),
  );
}
