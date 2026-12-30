import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand.dart' show BottomBar;
import 'looks.dart';

/// The Supademy look on the phone, the same as the website's: one colour for everything you can press, a touch of gold, and quiet
/// surfaces. A person (or their school) can choose another look, another colour and other corners: see [LookChoice] and looks.dart.
const kBlue = Color(0xFF2546D2), kInk = Color(0xFF161D33), kYellow = Color(0xFFFFC642);

/// The flag's colours, softened, for the thread and for "when" on the next-up list.
const kFlagGreen = Color(0xFF4A9068), kFlagYellow = Color(0xFFE4C566), kFlagRed = Color(0xFFC4655C);

/// What was chosen: a look by its id ('' for Supademy's own), a colour for what can be pressed, and the corners ('', 'square', 'round').
class LookChoice {
  const LookChoice({this.skin = '', this.color, this.corners = ''});
  final String skin, corners;
  final Color? color;
  Look get look => looks.firstWhere((l) => l.id == skin, orElse: () => looks.first);
  @override
  bool operator ==(Object other) => other is LookChoice && other.skin == skin && other.color == color && other.corners == corners;
  @override
  int get hashCode => Object.hash(skin, color, corners);
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

Color _until(Color c, Color towards, Color paper, double want) {
  var x = c;
  for (var i = 1; i <= 25 && _contrast(x, paper) < want; i++) {
    x = Color.lerp(c, towards, i * .04)!;
  }
  return x;
}

/// Any colour, made readable: dark enough for white words by day, light enough for dark words at night (the website does the same).
({Color brand, Color ink}) readable(Color c, Brightness b) {
  const night = Color(0xFF1A1E2A);
  return b == Brightness.dark
      ? (brand: _until(c, Colors.white, night, 6), ink: _until(c, Colors.white, night, 8))
      : (brand: _until(c, Colors.black, Colors.white, 4.9), ink: _until(c, Colors.black, Colors.white, 7));
}

/// The corners of the look in use, for blocks that draw themselves.
class LookShape extends ThemeExtension<LookShape> {
  const LookShape({this.card = kRound, this.control = kRoundSmall});
  final double card, control;
  static LookShape of(BuildContext context) => Theme.of(context).extension<LookShape>() ?? const LookShape();
  @override
  LookShape copyWith({double? card, double? control}) => LookShape(card: card ?? this.card, control: control ?? this.control);
  @override
  LookShape lerp(LookShape? other, double t) => t < .5 ? this : other ?? this;
}

/// The one pale wash behind headings, main cards and icon tiles, and the line around them.
LinearGradient washOf(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [for (final a in const [.13, .04]) Color.lerp(cs.surfaceContainerLow, cs.primary, a)!]);
}

Color edgeOf(BuildContext context) => Color.lerp(Theme.of(context).colorScheme.surfaceContainerLow, Theme.of(context).colorScheme.primary, .22)!;

/// The product colours of the icon tiles (the website uses the same).
const kLabs = Color(0xFF0B7A75), kLearn = Color(0xFF35558A), kTutors = Color(0xFF0F7A3E), kCompete = Color(0xFFD0342C),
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
List<BoxShadow> softShadow(Brightness b) => b == Brightness.dark ? const [] : const [BoxShadow(color: Color(0x0D16224A), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x1416224A), blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)];

ThemeData supademyTheme(Brightness b, [LookChoice choice = const LookChoice()]) {
  final dark = b == Brightness.dark, look = choice.look, tone = dark ? look.night : look.day, own = choice.color == null ? null : readable(choice.color!, b);
  final brand = own?.brand ?? tone.brand, brandInk = own?.ink ?? tone.brandInk;
  final page = tone.page, card = tone.card, soft = tone.soft, line = tone.line, ink = tone.ink, onBrand = dark ? page : Colors.white;
  final cs = ColorScheme.fromSeed(seedColor: brand, brightness: b).copyWith(
    primary: brand,
    onPrimary: onBrand,
    primaryContainer: Color.lerp(card, brand, dark ? .18 : .12),
    onPrimaryContainer: brandInk,
    secondary: look.spark,
    onSecondary: look.onSpark,
    secondaryContainer: dark ? const Color(0xFF3A300C) : const Color(0xFFFFF0C2),
    onSecondaryContainer: dark ? const Color(0xFFFFE08A) : const Color(0xFF4A3600),
    tertiary: dark ? const Color(0xFFFF8F86) : look.warn,
    onTertiary: dark ? const Color(0xFF2E0604) : Colors.white,
    tertiaryContainer: dark ? const Color(0xFF3A2010) : const Color(0xFFFFF0DF),
    onTertiaryContainer: dark ? const Color(0xFFFFCFA8) : const Color(0xFF8A2A0C),
    errorContainer: dark ? const Color(0xFF4A1A0C) : const Color(0xFFFFE4CC),
    onErrorContainer: dark ? const Color(0xFFFFD0B8) : const Color(0xFF8A1C0C),
    surface: page,
    onSurface: ink,
    onSurfaceVariant: tone.quiet,
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: card,
    surfaceContainerHigh: soft,
    surfaceContainerHighest: soft,
    outline: Color.lerp(line, ink, .42),
    outlineVariant: line,
  );
  final shape = switch (choice.corners) { 'square' => const LookShape(card: 4, control: 4), 'round' => const LookShape(card: 22, control: 24), _ => const LookShape() };
  const display = TextStyle(fontFamily: kDisplay, fontFamilyFallback: kFallback, fontWeight: FontWeight.w800);
  final control = RoundedRectangleBorder(borderRadius: BorderRadius.circular(shape.control));
  final edge = BorderSide(color: line);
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
    extensions: [shape],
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
    cardTheme: CardThemeData(margin: const EdgeInsets.symmetric(vertical: 5), color: card, elevation: dark ? 0 : 1, shadowColor: const Color(0x3816224A), surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(shape.card), side: edge)),
    dividerTheme: DividerThemeData(color: line),
    navigationBarTheme: NavigationBarThemeData(
      // the tile behind the chosen place is drawn by the bar itself (BottomBar), around the picture and the word
      backgroundColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      height: BottomBar.height,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: kText, fontFamilyFallback: kFallback, fontSize: 11.5, letterSpacing: 0, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600, color: s.contains(WidgetState.selected) ? cs.onPrimaryContainer : cs.onSurfaceVariant)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? cs.onPrimaryContainer : cs.onSurfaceVariant)),
    ),
    // one colour for the main thing to press
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: onBrand, minimumSize: const Size(48, 46), shape: control, elevation: 0, textStyle: plain(15, 1.2, FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46), shape: control, side: edge, backgroundColor: card, foregroundColor: ink, iconColor: cs.primary, textStyle: plain(14.5, 1.2, FontWeight.w600))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: control, textStyle: plain(14.5, 1.2, FontWeight.w600))),
    // short labels such as x² and |x| are a few thin strokes: in the lighter grey, at a regular weight, they are too faint
    segmentedButtonTheme: SegmentedButtonThemeData(style: SegmentedButton.styleFrom(foregroundColor: cs.onSurface, textStyle: const TextStyle(fontWeight: FontWeight.w600))),
    // the chosen filter has the colour of the buttons, as on the website, and needs no tick
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : card),
      side: WidgetStateBorderSide.resolveWith((s) => s.contains(WidgetState.selected) ? BorderSide(color: brand) : edge),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: plain(13.5, 1.25, FontWeight.w600).copyWith(color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? onBrand : ink)),
      secondaryLabelStyle: plain(13.5, 1.25, FontWeight.w600).copyWith(color: onBrand),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20)))),
    dialogTheme: DialogThemeData(backgroundColor: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: control),
    listTileTheme: ListTileThemeData(iconColor: cs.primary),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(shape.control)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(shape.control), borderSide: edge),
    ),
  );
}
