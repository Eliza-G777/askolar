import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The Supademy mark, the same drawing as the website's: a hexagon whose two folded ribbons make an S, from blue to midnight.
class SupademyMark extends StatelessWidget {
  const SupademyMark({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(label: 'Supademy', child: CustomPaint(size: Size.square(size), painter: _MarkPainter(Theme.of(context))));
}

/// The name beside the mark, in the app's plain bold letters, set close.
class SupademyName extends StatelessWidget {
  const SupademyName({super.key, this.size = 22});
  final double size;
  @override
  Widget build(BuildContext context) => Text('Supademy', maxLines: 1, style: TextStyle(fontFamily: 'Inter', fontSize: size, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: size * -.035, color: Theme.of(context).colorScheme.onSurface));
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(ThemeData theme)
      : colors = theme.colorScheme.primary == const Color(0xFF101A3A)
            ? const [Color(0xFF2F5BFF), Color(0xFF101A3A)]
            : theme.colorScheme.primary == const Color(0xFFA3B5FF)
                ? const [Colors.white, Color(0xFFA3B5FF)]
                : [theme.colorScheme.primary, theme.colorScheme.primary];
  final List<Color> colors;

  /// One ribbon around the middle of the mark; the other is the same one turned half a circle.
  static final _ribbon = Path()
    ..moveTo(7, -62)
    ..lineTo(57, -34.3)
    ..quadraticBezierTo(62, -31.5, 57, -28.7)
    ..lineTo(40.5, -19.6)
    ..quadraticBezierTo(36.5, -17.4, 32.5, -19.6)
    ..lineTo(-4, -40.3)
    ..quadraticBezierTo(-9, -43, -14, -40.3)
    ..lineTo(-25, -34)
    ..cubicTo(-36, -27.5, -36, -18.5, -26, -12)
    ..lineTo(13, 12.4)
    ..cubicTo(19.5, 16.5, 19.5, 19, 12.8, 22.6)
    ..lineTo(5, 26.7)
    ..quadraticBezierTo(0, 29.4, -5, 26.6)
    ..lineTo(-56, -3.2)
    ..quadraticBezierTo(-61.5, -6.4, -61.5, -12.5)
    ..lineTo(-61.5, -26.5)
    ..quadraticBezierTo(-61.5, -31.5, -57, -34.2)
    ..lineTo(-7, -62)
    ..quadraticBezierTo(0, -66, 7, -62)
    ..close();
  static final _mark = Path()
    ..addPath(_ribbon, Offset.zero)
    ..addPath(_ribbon, Offset.zero, matrix4: (Matrix4.identity()..rotateZ(math.pi)).storage);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 139);
    canvas.drawPath(_mark, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors, stops: const [0, .9]).createShader(const Rect.fromLTWH(-69, -69, 138, 138)));
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.colors != colors;
}

/// An icon on a rounded square, like the apps on a phone's home screen: the look's colour, a little lighter at the top.
/// Decoration only: the name is always written next to it.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.size = 52});
  final IconData icon;
  final double size;

  /// From the brighter colour down to the main one, as on Supademy's own icon.
  static List<Color> _tile(BuildContext context) {
    final main = Theme.of(context).colorScheme.primary, accent = LookShape.of(context).accent ?? main;
    return [accent == main ? Color.lerp(main, Colors.white, .2)! : Color.lerp(main, accent, .7)!, main];
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _tile(context)),
            borderRadius: BorderRadius.circular(size * .27),
          ),
          child: Icon(icon, size: size * .54, color: Theme.of(context).colorScheme.onPrimary),
        ),
      );
}

/// The small coloured square at the start of a row in a list of settings.
class RowIcon extends StatelessWidget {
  const RowIcon(this.icon, this.color, {super.key});
  final IconData icon;
  final Color color;
  static const blue = Color(0xFF2F6BFF), green = Color(0xFF2E9E50), orange = Color(0xFFD9730D), red = Color(0xFFD63B30), purple = Color(0xFF7C4DDB), grey = Color(0xFF6B7280);
  @override
  Widget build(BuildContext context) => Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 20, color: Colors.white),
      );
}

/// The flag's green, yellow and red as one thread, along the foot of the lab of the day.
class FlagThread extends StatelessWidget {
  const FlagThread({super.key, this.height = 4});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: const Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: ColoredBox(color: kFlagGreen)),
            Expanded(child: ColoredBox(color: kFlagYellow)),
            Expanded(child: ColoredBox(color: kFlagRed)),
          ]),
        ),
      );
}

/// The one heading block on a screen (a greeting, a summary of where you are): a pale wash with dark words and a few
/// letters of the fidel chart, as on the website.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 18)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, round = BorderRadius.circular(LookShape.of(context).card);
    return ClipRRect(
        borderRadius: round,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: washOf(context)),
          child: Stack(children: [
            Positioned(
              right: -4,
              top: -2,
              child: ExcludeSemantics(
                // fainter with each line, so that they never compete with the words on the card
                child: Text.rich(TextSpan(children: [
                  for (final (line, a) in const [('\u1200 \u1201 \u1202', .13), ('\n\u1208 \u1209 \u120A', .08), ('\n\u1218 \u1219 \u121A', .04)])
                    TextSpan(text: line, style: TextStyle(color: cs.primary.withValues(alpha: a))),
                ]), textAlign: TextAlign.right, textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontFamily: kEthiopic, fontSize: 28, height: 1.2, fontWeight: FontWeight.w700)),
              ),
            ),
            Padding(padding: padding, child: child),
          ]),
        ),
      );
  }
}

/// What opens a product's page (Tutors, Compete, Explore), as on the website: the product, one strong line, what it is, what
/// one can do, and a few figures.
class PageHero extends StatelessWidget {
  const PageHero({super.key, required this.icon, required this.name, required this.title, required this.text, this.actions = const [], this.figures = const [], this.small = false});
  /// A lower heading, without the text, for a page people come back to for what is under it.
  final bool small;
  final IconData icon;
  final String name, title, text;
  final List<Widget> actions;
  final List<(int, String)> figures;
  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    return HeroCard(
      padding: small ? const EdgeInsets.fromLTRB(16, 14, 16, 18) : const EdgeInsets.fromLTRB(18, 18, 18, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(kRoundSmall)), child: Icon(icon, size: 21, color: cs.onPrimary)),
          const SizedBox(width: 10),
          Flexible(child: Text(name, style: tt.labelLarge)),
        ]),
        SizedBox(height: small ? 8 : 12),
        Semantics(header: true, child: Text(title, style: small ? tt.titleLarge : tt.headlineMedium)),
        if (!small) const SizedBox(height: 8),
        if (!small) Text(text, style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant)),
        if (actions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Wrap(spacing: 10, runSpacing: 10, children: actions)),
        if (figures.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: Wrap(spacing: 20, runSpacing: 4, children: [
          for (final (n, word) in figures) Text.rich(TextSpan(children: [TextSpan(text: '$n ', style: tt.titleLarge), TextSpan(text: word, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))])),
        ])),
      ]),
    );
  }
}

/// The five places at the foot of the app, on a pane that floats above the page. The chosen one stands on a tile of the look's colour.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.selected, required this.count, required this.child});
  final int selected, count;
  final Widget child;
  static const height = 62.0;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context), still = MediaQuery.disableAnimationsOf(context);
    final below = MediaQuery.viewPaddingOf(context).bottom, narrow = MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 8 : 14, 2, narrow ? 8 : 14, below > 12 ? below - 4 : 12),
      child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: DecoratedBox(
      decoration: BoxDecoration(
        color: t.cardTheme.color,
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: (t.dividerTheme.color ?? t.colorScheme.outlineVariant).withValues(alpha: .7)),
        boxShadow: const [BoxShadow(color: Color(0x2416224A), blurRadius: 24, offset: Offset(0, 8), spreadRadius: -6)],
      ),
      child: Stack(children: [
        Positioned(
          left: 0, right: 0, top: 0, height: height,
          child: AnimatedAlign(
            duration: Duration(milliseconds: still ? 0 : 200), curve: Curves.easeOut,
            alignment: AlignmentDirectional(count < 2 ? 0 : 2 * selected / (count - 1) - 1, 0),
            child: FractionallySizedBox(widthFactor: 1 / count, heightFactor: 1, child: Padding(padding: const EdgeInsets.all(4), child: DecoratedBox(decoration: BoxDecoration(color: t.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(height / 2 - 4))))),
          ),
        ),
        MediaQuery.removePadding(context: context, removeBottom: true, child: child),
      ]),
    ))));
  }
}

/// A colour picked for daylight, lightened at night so words and icons stay readable on the dark page.
Color atNight(Brightness b, Color c) => b == Brightness.dark ? Color.lerp(c, Colors.white, .45)! : c;

class SheetHeader extends StatelessWidget {
  const SheetHeader({super.key, required this.icon, required this.title, this.subtitle = '', this.color});
  final IconData icon;
  final String title, subtitle;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final c = color == null ? cs.primary : atNight(Theme.of(context).brightness, color!);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 48, height: 48,
        decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(15)),
        child: Icon(icon, color: c, size: 26),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: tt.titleLarge?.copyWith(height: 1.2)),
        if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant))),
      ])),
    ]);
  }
}

/// A quiet tinted box for a titled block of text (instructions, feedback, takeaways).
class InfoBox extends StatelessWidget {
  const InfoBox({super.key, required this.title, required this.child, this.icon, this.color});
  final String title;
  final Widget child;
  final IconData? icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, c = color == null ? cs.primary : atNight(Theme.of(context).brightness, color!);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.withValues(alpha: .08), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withValues(alpha: .18))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[Icon(icon, size: 18, color: c), const SizedBox(width: 6)],
          // a long title (a translation, a large text size) wraps instead of running off the box
          Flexible(child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 6),
        child,
      ]),
    );
  }
}

/// A day as a small tile: the number over the month. Used for lectures, calendar days and tutoring sessions.
class DateBadge extends StatelessWidget {
  const DateBadge({super.key, required this.date, required this.color});
  final DateTime? date;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark, tt = Theme.of(context).textTheme;
    final ink = Color.lerp(color, dark ? Colors.white : Colors.black, dark ? .35 : .15)!;
    const m = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    return Container(
      width: 50, padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)),
      child: date == null
          ? Icon(Icons.event, color: ink)
          // a list row gives the tile a fixed height: with large text the date shrinks to fit it
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${date!.day}', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: ink, height: 1.1)),
                Text(m[date!.month - 1], style: tt.labelSmall?.copyWith(color: ink, fontWeight: FontWeight.w700)),
              ]),
            ),
    );
  }
}

/// A small tinted word, with an optional icon.
class SmallChip extends StatelessWidget {
  const SmallChip(this.text, {super.key, this.color, this.icon});
  final String text;
  final Color? color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final base = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    // small coloured words stay readable: a darker ink on light cards, a lighter one on dark ones
    final c = color == null ? base : Color.lerp(base, Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black, Theme.of(context).brightness == Brightness.dark ? .5 : .22)!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: c), const SizedBox(width: 4)],
        Flexible(child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// One figure in a [Register]. [color] is only for a figure that needs attention.
class Figure {
  const Figure(this.value, this.label, {this.color});
  final int value;
  final String label;
  final Color? color;
}

/// Figures ruled off like a mark book: one sheet, a brand line on top,
/// thin lines between, no icons or coloured boxes.
class Register extends StatelessWidget {
  const Register(this.figures, {super.key, this.columns = 3});
  final List<Figure> figures;
  final int columns;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), cs = theme.colorScheme;
    final rule = BorderSide(color: edgeOf(context));
    Widget cell(int i) {
      final f = figures[i];
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
        child: MergeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${f.value}', style: theme.textTheme.headlineMedium?.copyWith(color: f.color)),
            Text(f.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
          ]),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(kRound),
      child: Container(
        decoration: BoxDecoration(color: theme.cardTheme.color ?? cs.surface, border: Border(top: BorderSide(color: cs.primary, width: 3))),
        // a table gives each row the height its longest label really takes
        child: Table(border: TableBorder(horizontalInside: rule, verticalInside: rule), children: [
          for (var r = 0; r < figures.length; r += columns)
            TableRow(children: [for (var i = r; i < r + columns; i++) i < figures.length ? cell(i) : const SizedBox.shrink()]),
        ]),
      ),
    );
  }
}

/// What a list looks like while it is on its way: quiet rows in the shape of what comes,
/// so the screen does not jump when it arrives. Still on purpose (cheap phones).
class Loading extends StatelessWidget {
  const Loading({super.key, this.rows = 4});
  final int rows;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface.withValues(alpha: .08);
    Widget bar(double width, double height) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: width,
          child: Container(height: height, decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(4))),
        );
    return Semantics(
      label: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(children: [
          for (var i = 0; i < rows; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DecoratedBox(
                decoration: BoxDecoration(color: theme.cardTheme.color ?? theme.colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: edgeOf(context))),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(10))),
                    const SizedBox(width: 12),
                    Expanded(child: Column(children: [bar(i.isEven ? .7 : .55, 12), const SizedBox(height: 8), bar(i.isEven ? .45 : .65, 10)])),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Something did not load: what happened, and the one thing to do about it.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.text, required this.again, required this.onRetry});
  final String text, again;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_off_outlined, size: 40, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(again)),
          ]),
        ),
      );
}

/// The colour of an icon on a chip that is chosen: the same as its words (a chip does not colour its icon by itself).
Color? onChosenChip(BuildContext context) => ChipTheme.of(context).secondaryLabelStyle?.color;
