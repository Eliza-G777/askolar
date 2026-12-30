import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'brand.dart' show BottomBar;
import 'looks.dart';

/// The Supademy look on the phone, the same as the website's: one colour for everything you can press, a touch of gold, and quiet
/// surfaces. A person (or their school) can choose another look, another colour and other corners: see [LookChoice] and looks.dart.
const kInk = Color(0xFF121A35), kYellow = Color(0xFFFFC642);

/// A soft green and red for "when" on the next-up list.
const kFlagGreen = Color(0xFF4A9068), kFlagRed = Color(0xFFC4655C);

/// What was chosen: a look by its id ('' for Supademy's own), a colour for what can be pressed, and the corners ('', 'square', 'round').
class LookChoice {
  const LookChoice({this.skin = '', this.color, this.corners = '', this.tongue = ''});

  /// tongue: the language whose own colours show (see `tongues` in looks.dart), '' for none.
  final String skin, corners, tongue;
  final Color? color;
  Look get look => looks.firstWhere((l) => l.id == skin, orElse: () => looks.first);
  @override
  bool operator ==(Object other) => other is LookChoice && other.skin == skin && other.color == color && other.corners == corners && other.tongue == tongue;
  @override
  int get hashCode => Object.hash(skin, color, corners, tongue);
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
  const LookShape({this.card = kRound, this.control = kRoundSmall, this.accent, this.band});
  final double card, control;

  /// The brighter colour beside the main one, for tints and the top of an icon tile.
  final Color? accent;

  /// The colours of the language on screen, as a thin band (null: none).
  final List<Color>? band;
  static LookShape of(BuildContext context) => Theme.of(context).extension<LookShape>() ?? const LookShape();
  @override
  LookShape copyWith({double? card, double? control, Color? accent, List<Color>? band}) => LookShape(card: card ?? this.card, control: control ?? this.control, accent: accent ?? this.accent, band: band ?? this.band);
  @override
  LookShape lerp(LookShape? other, double t) => t < .5 ? this : other ?? this;
}

/// The one pale, flat tint behind headings and main cards; the line around them; and the quiet square behind an icon.
Color washOf(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return Color.lerp(cs.surfaceContainerLow, LookShape.of(context).accent ?? cs.primary, .1)!;
}

Color quietOf(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  return Color.lerp(cs.surfaceContainerLow, cs.onSurface, .05)!;
}

Color edgeOf(BuildContext context) => Color.lerp(Theme.of(context).colorScheme.surfaceContainerLow, LookShape.of(context).accent ?? Theme.of(context).colorScheme.primary, .22)!;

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
const kRound = 18.0, kRoundSmall = 13.0;

/// The soft shadow under cards and panels, as on the website. None at night, where a shadow is only dirt.
List<BoxShadow> softShadow(Brightness b) => b == Brightness.dark ? const [] : const [BoxShadow(color: Color(0x0D16224A), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x1416224A), blurRadius: 16, offset: Offset(0, 6), spreadRadius: -4)];

ThemeData supademyTheme(Brightness b, [LookChoice choice = const LookChoice()]) {
  final dark = b == Brightness.dark, look = choice.look, tone = dark ? look.night : look.day, own = choice.color == null ? null : readable(choice.color!, b);
  final brand = own?.brand ?? tone.brand, brandInk = own?.ink ?? tone.brandInk;
  final tongue = look.id == looks.first.id && own == null ? tongues[choice.tongue] : null;
  final accent = tongue != null ? (dark ? tongue.$3 : tongue.$2) : look.id == looks.first.id ? own?.brand ?? tone.accent : brand;
  // as in an iPhone's settings: white groups without lines, on a page one shade darker than they are
  final page = dark ? tone.page : Color.lerp(tone.page, tone.ink, .035)!, card = tone.card, soft = tone.soft, line = tone.line, ink = tone.ink, onBrand = dark ? page : Colors.white, plainEdge = look.id == 'contrast';
  final cs = ColorScheme.fromSeed(seedColor: brand, brightness: b).copyWith(
    primary: brand,
    onPrimary: onBrand,
    primaryContainer: Color.lerp(card, accent, dark ? .18 : .12),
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
  final shape = switch (choice.corners) { 'square' => const LookShape(card: 4, control: 4), 'round' => const LookShape(card: 26, control: 24), _ => const LookShape() };
  const display = TextStyle(fontFamily: kText, fontFamilyFallback: kFallback, fontWeight: FontWeight.w700);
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
    extensions: [shape.copyWith(accent: accent, band: tongue?.$1)],
    scaffoldBackgroundColor: page,
    textTheme: TextTheme(
      headlineLarge: display.copyWith(fontSize: 32, height: 1.15, letterSpacing: -.8), headlineMedium: display.copyWith(fontSize: 27, height: 1.2, letterSpacing: -.6),
      headlineSmall: display.copyWith(fontSize: 23, height: 1.25, letterSpacing: -.45), titleLarge: display.copyWith(fontSize: 19.5, height: 1.25, letterSpacing: -.35),
      titleMedium: plain(16, 1.35, FontWeight.w600), titleSmall: plain(14.5, 1.35, FontWeight.w600),
      bodyLarge: plain(15.5, 1.5), bodyMedium: plain(14.5, 1.45), bodySmall: plain(12.5, 1.4),
      labelLarge: plain(14.5, 1.3, FontWeight.w600), labelMedium: plain(12.5, 1.3, FontWeight.w600), labelSmall: plain(11.5, 1.3, FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: brand),
      actionsIconTheme: IconThemeData(color: brand),
      titleTextStyle: plain(17.5, 1.25, FontWeight.w600).copyWith(color: ink, letterSpacing: -.2),
    ),
    // pages slide in from the side and go back with a swipe, and the arrow back is a chevron, on every phone
    pageTransitionsTheme: PageTransitionsTheme(builders: {for (final p in TargetPlatform.values) p: const CupertinoPageTransitionsBuilder()}),
    actionIconTheme: ActionIconThemeData(backButtonIconBuilder: (_) => const Icon(Icons.arrow_back_ios_new_rounded, size: 22)),
    switchTheme: SwitchThemeData(
      thumbIcon: const WidgetStatePropertyAll(Icon(null)),   // the same large knob, on or off
      thumbColor: WidgetStatePropertyAll(dark ? ink : Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? (dark ? const Color(0xFF2C8A4B) : const Color(0xFF2E9E50)) : Color.lerp(card, ink, dark ? .26 : .2)),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(shape.control + 6)),
      splashBorderRadius: BorderRadius.circular(shape.control + 6),
      labelColor: brandInk,
      unselectedLabelColor: tone.quiet,
      labelStyle: plain(14.5, 1.2, FontWeight.w700),
      unselectedLabelStyle: plain(14.5, 1.2, FontWeight.w600),
    ),
    cardTheme: CardThemeData(margin: const EdgeInsets.symmetric(vertical: 5), color: card, elevation: 0, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(shape.card), side: plainEdge ? edge : BorderSide.none)),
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
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: brand, foregroundColor: onBrand, minimumSize: const Size(48, 48), shape: control, elevation: 0, textStyle: plain(15, 1.2, FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46), shape: control, side: edge, backgroundColor: card, foregroundColor: ink, iconColor: cs.primary, textStyle: plain(14.5, 1.2, FontWeight.w600))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: control, textStyle: plain(14.5, 1.2, FontWeight.w600))),
    // short labels such as x² and |x| are a few thin strokes: in the lighter grey, at a regular weight, they are too faint
    segmentedButtonTheme: SegmentedButtonThemeData(style: SegmentedButton.styleFrom(backgroundColor: card, foregroundColor: ink, selectedBackgroundColor: cs.primaryContainer, selectedForegroundColor: brandInk, side: BorderSide(color: line), shape: control, textStyle: const TextStyle(fontWeight: FontWeight.w600))),
    // the chosen filter has the colour of the buttons, as on the website, and needs no tick
    chipTheme: ChipThemeData(
      color: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? brand : card),
      side: WidgetStateBorderSide.resolveWith((s) => s.contains(WidgetState.selected) ? BorderSide(color: brand) : edge),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: plain(13.5, 1.25, FontWeight.w600).copyWith(color: WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? onBrand : ink)),
      secondaryLabelStyle: plain(13.5, 1.25, FontWeight.w600).copyWith(color: onBrand),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: card, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
    dialogTheme: DialogThemeData(backgroundColor: card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26))),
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
