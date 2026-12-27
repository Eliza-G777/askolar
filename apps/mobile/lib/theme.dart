import 'package:material_ui/material_ui.dart';

/// The Askolar look on the phone, matching the website, chosen to be easy on the eyes: chalk blue for headings and the words
/// you can tap, a soft gold for the main action and the chosen tab, red only for what needs attention, and the flag's green,
/// yellow and red as one gentle thread (see FlagThread). Big blocks are a pale wash, never a dark slab.
const kBlue = Color(0xFF35558A), kNavy = Color(0xFF2A3652), kInk = Color(0xFF23304A), kYellow = Color(0xFFE9BE62), kRed = Color(0xFFB8514A);

/// The flag's colours, softened, for the thread and for "when" on the next-up list.
const kFlagGreen = Color(0xFF4A9068), kFlagYellow = Color(0xFFE4C566), kFlagRed = Color(0xFFC4655C);

/// The one pale wash behind headings, main cards and icon tiles, and the line around them.
LinearGradient washOf(Brightness b) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: b == Brightness.dark ? const [Color(0xFF23344C), Color(0xFF1D2737)] : const [Color(0xFFE1EDFB), Color(0xFFF2F8FD)]);
Color edgeOf(Brightness b) => b == Brightness.dark ? const Color(0xFF2F4766) : const Color(0xFFD2E4F8);

/// The product colours of the icon tiles (the website uses the same).
const kLabs = Color(0xFF0B7A75), kLearn = kBlue, kTutors = Color(0xFF0F7A3E), kCompete = Color(0xFFD0342C),
    kSchools = Color(0xFFA35C00), kBooks = Color(0xFF3F4E66);

/// The heading font (Latin; Amharic headings fall back to the phone's own Ethiopic font).
const kDisplay = 'Bricolage';

ThemeData askolarTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final page = dark ? const Color(0xFF12161F) : const Color(0xFFF8F9FB);
  final card = dark ? const Color(0xFF1A202C) : Colors.white;
  final soft = dark ? const Color(0xFF202A3B) : const Color(0xFFF0F3F8);
  final line = dark ? const Color(0xFF2B3445) : const Color(0xFFDFE4EC);
  final ink = dark ? const Color(0xFFE3E8F0) : kInk;
  final cs = ColorScheme.fromSeed(seedColor: kBlue, brightness: b).copyWith(
    primary: dark ? const Color(0xFF8FAADB) : kBlue,
    onPrimary: dark ? const Color(0xFF12161F) : Colors.white,
    primaryContainer: dark ? const Color(0xFF2A3A57) : const Color(0xFFE3EDFA),
    onPrimaryContainer: dark ? const Color(0xFFD8E4F8) : kNavy,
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
    onSurfaceVariant: dark ? const Color(0xFF9CA7B9) : const Color(0xFF59657A),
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
    // short labels such as x² and |x| are a few thin strokes: in the lighter grey, at a regular weight, they are too faint
    segmentedButtonTheme: SegmentedButtonThemeData(style: SegmentedButton.styleFrom(foregroundColor: cs.onSurface, textStyle: const TextStyle(fontWeight: FontWeight.w600))),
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
