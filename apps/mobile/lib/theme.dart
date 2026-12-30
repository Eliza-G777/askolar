import 'package:material_ui/material_ui.dart';

import 'brand.dart' show BottomBar;

/// The Supademy look on the phone, matching the website, chosen to be easy on the eyes: chalk blue for headings and the words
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

/// The font of everything else, the website's (Latin; Amharic falls back to the phone's own Ethiopic font).
const kText = 'Inter';

/// Amharic letters, packed with the app so that they look the same on every phone; the other two fonts have none.
const kEthiopic = 'NotoEthiopic';
const kFallback = [kEthiopic];

/// Corners: cards and panels, then buttons and fields.
const kRound = 14.0, kRoundSmall = 10.0;

/// The soft shadow under cards and panels, as on the website. None at night, where a shadow is only dirt.
List<BoxShadow> softShadow(Brightness b) => b == Brightness.dark ? const [] : const [BoxShadow(color: Color(0x0D23304A), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x1423304A), blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)];

/// The gold button's darker foot, which makes it stand up from the page.
class RaisedEdge extends RoundedRectangleBorder {
  const RaisedEdge({super.side, super.borderRadius});
  static const foot = Color(0xFFB07A00), depth = 3.0;
  @override
  RaisedEdge copyWith({BorderSide? side, BorderRadiusGeometry? borderRadius}) => RaisedEdge(side: side ?? this.side, borderRadius: borderRadius ?? this.borderRadius);
  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => this;
  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b;
  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final face = borderRadius.resolve(textDirection).toRRect(rect);
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRRect(face.shift(const Offset(0, depth))), Path()..addRRect(face)), Paint()..color = foot);
    super.paint(canvas, rect, textDirection: textDirection);
  }
}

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
  const display = TextStyle(fontFamily: kDisplay, fontFamilyFallback: kFallback, fontWeight: FontWeight.w800);
  final control = RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRoundSmall));
  final edge = BorderSide(color: line);
  final chosen = dark ? const Color(0xFFD8E4F8) : kNavy, onChosen = dark ? const Color(0xFF12161F) : Colors.white;
  // Inter is set without the extra space between letters that Material gives its own font
  TextStyle plain(double size, double height, [FontWeight w = FontWeight.w400]) => TextStyle(fontFamily: kText, fontFamilyFallback: kFallback, fontSize: size, height: height, letterSpacing: 0, fontWeight: w);
  return ThemeData(
    fontFamily: kText,
    fontFamilyFallback: kFallback,
    useMaterial3: true,
    // the browser preview too is spaced as on a phone, not as on a computer
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    colorScheme: cs,
    scaffoldBackgroundColor: page,
    textTheme: TextTheme(
      headlineLarge: display.copyWith(fontSize: 32, height: 1.12, letterSpacing: -.4), headlineMedium: display.copyWith(fontSize: 27, height: 1.15, letterSpacing: -.3),
      headlineSmall: display.copyWith(fontSize: 23, height: 1.2, letterSpacing: -.2), titleLarge: display.copyWith(fontSize: 20, height: 1.25, letterSpacing: -.1),
      titleMedium: plain(16, 1.35, FontWeight.w600), titleSmall: plain(14.5, 1.35, FontWeight.w600),
      bodyLarge: plain(15.5, 1.5), bodyMedium: plain(14.5, 1.45), bodySmall: plain(12.5, 1.4),
      labelLarge: plain(14.5, 1.3, FontWeight.w600), labelMedium: plain(12.5, 1.3, FontWeight.w600), labelSmall: plain(11.5, 1.3, FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: kDisplay, fontFamilyFallback: kFallback, fontWeight: FontWeight.w800, fontSize: 20, color: ink),
    ),
    cardTheme: CardThemeData(margin: const EdgeInsets.symmetric(vertical: 5), color: card, elevation: dark ? 0 : 2, shadowColor: const Color(0x3823304A), surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kRound), side: edge)),
    dividerTheme: DividerThemeData(color: line),
    navigationBarTheme: NavigationBarThemeData(
      // the gold tile behind the chosen place is drawn by the bar itself (BottomBar), around the picture and the word
      backgroundColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      height: BottomBar.height,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: kText, fontFamilyFallback: kFallback, fontSize: 11.5, letterSpacing: 0, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600, color: s.contains(WidgetState.selected) ? kInk : cs.onSurfaceVariant)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? kInk : cs.onSurfaceVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: kYellow, foregroundColor: kInk, minimumSize: const Size(48, 46), textStyle: plain(15, 1.2, FontWeight.w700)).copyWith(
        shape: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) || s.contains(WidgetState.pressed) ? control : RaisedEdge(borderRadius: BorderRadius.circular(kRoundSmall))))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46), shape: control, side: edge, backgroundColor: card, foregroundColor: ink, iconColor: cs.primary, textStyle: plain(14.5, 1.2, FontWeight.w600))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: control, textStyle: plain(14.5, 1.2, FontWeight.w600))),
    // short labels such as x² and |x| are a few thin strokes: in the lighter grey, at a regular weight, they are too faint
    segmentedButtonTheme: SegmentedButtonThemeData(style: SegmentedButton.styleFrom(foregroundColor: cs.onSurface, textStyle: const TextStyle(fontWeight: FontWeight.w600))),
    // the chosen filter is navy with pale words, as on the website, and needs no tick
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? chosen : card),
      side: WidgetStateBorderSide.resolveWith((s) => s.contains(WidgetState.selected) ? BorderSide(color: chosen) : edge),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: plain(13.5, 1.25, FontWeight.w600).copyWith(color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? onChosen : ink)),
      secondaryLabelStyle: plain(13.5, 1.25, FontWeight.w600).copyWith(color: onChosen),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20)))),
    dialogTheme: DialogThemeData(backgroundColor: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: control),
    listTileTheme: ListTileThemeData(iconColor: cs.primary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(kRoundSmall)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(kRoundSmall), borderSide: edge),
    ),
  );
}
