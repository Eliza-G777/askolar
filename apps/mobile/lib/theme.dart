import 'package:material_ui/material_ui.dart';

/// The Askolar look on the phone, matching the website: white cards with a fine ink-blue border, blue ink for words and what you
/// can tap, Meskel yellow for the main action and the chosen tab, red only for what needs attention, and a deep blue night theme.
const kBlue = Color(0xFF1B1F8A), kNavy = Color(0xFF1B1F8A), kInk = Color(0xFF16183B), kYellow = Color(0xFFFFC61A), kRed = Color(0xFFD0342C);

/// The product colours of the letter tiles (the website uses the same).
const kLabs = Color(0xFF0B7A75), kLearn = Color(0xFF2A2FC0), kTutors = Color(0xFF0F7A3E), kCompete = Color(0xFFD0342C),
    kSchools = Color(0xFFA35C00), kBooks = Color(0xFF7A2E8E);

/// The heading font (Latin; Amharic headings fall back to the phone's own Ethiopic font).
const kDisplay = 'Bricolage';

ThemeData askolarTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final page = dark ? const Color(0xFF0D0E2B) : const Color(0xFFF4F5FC);
  final card = dark ? const Color(0xFF181A44) : Colors.white;
  final soft = dark ? const Color(0xFF1F2152) : const Color(0xFFECEDF8);
  final line = dark ? const Color(0xFF2E3170) : const Color(0xFFD8DAF0);
  final ink = dark ? const Color(0xFFECEDFF) : kInk;
  final cs = ColorScheme.fromSeed(seedColor: kBlue, brightness: b).copyWith(
    primary: dark ? const Color(0xFF9498FF) : kBlue,
    onPrimary: dark ? const Color(0xFF0D0E2B) : Colors.white,
    primaryContainer: dark ? const Color(0xFF2A2E74) : const Color(0xFFE3E5FA),
    onPrimaryContainer: dark ? const Color(0xFFDDDFFF) : kBlue,
    secondary: kYellow,
    onSecondary: kInk,
    secondaryContainer: dark ? const Color(0xFF3A300C) : const Color(0xFFFFF0C2),
    onSecondaryContainer: dark ? const Color(0xFFFFE08A) : const Color(0xFF4A3600),
    tertiary: dark ? const Color(0xFFFF8F86) : kRed,
    onTertiary: dark ? const Color(0xFF2E0604) : Colors.white,
    surface: page,
    onSurface: ink,
    onSurfaceVariant: dark ? const Color(0xFFAAAED6) : const Color(0xFF545880),
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    outline: dark ? const Color(0xFF777CB4) : const Color(0xFF8286AE),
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
