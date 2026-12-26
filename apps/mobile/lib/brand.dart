import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The Askolar mark, the same drawing as the website's: a blue square with a white A, a gold crossbar and a spark.
class AskolarMark extends StatelessWidget {
  const AskolarMark({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(label: 'Askolar', child: CustomPaint(size: Size.square(size), painter: const _MarkPainter()));
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40);
    const box = Rect.fromLTWH(0, 0, 40, 40);
    canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(11)),
        Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2563EB), kNavy]).createShader(box));
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const gold = Color(0xFFFFC533);
    final letter = Path()
      ..moveTo(10.8, 30.4)
      ..lineTo(19.1, 10.5)
      ..arcToPoint(const Offset(20.9, 10.5), radius: const Radius.circular(1))
      ..lineTo(29.2, 30.4);
    canvas.drawPath(letter, stroke(Colors.white, 3.6));
    canvas.drawLine(const Offset(14.6, 23.6), const Offset(25.4, 23.6), stroke(gold, 3.2));
    final spark = Path()
      ..moveTo(30.5, 5.6)
      ..relativeCubicTo(.4, 2.3, 1.3, 3.2, 3.6, 3.6)
      ..relativeCubicTo(-2.3, .4, -3.2, 1.3, -3.6, 3.6)
      ..relativeCubicTo(-.4, -2.3, -1.3, -3.2, -3.6, -3.6)
      ..relativeCubicTo(2.3, -.4, 3.2, -1.3, 3.6, -3.6)
      ..close();
    canvas.drawPath(spark, Paint()..color = gold);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// A square block of a product's colour with its icon, like the tiles on the website's home page.
/// Decoration only: the name is always written next to it.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, required this.color, this.ink = Colors.white, this.size = 52});
  final IconData icon;
  final Color color, ink;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * .14)),
          child: Icon(icon, size: size * .54, color: ink),
        ),
      );
}

/// The flag's green, yellow and red as one thread: under the top bar and along the foot of the blue cards.
class FlagThread extends StatelessWidget {
  const FlagThread({super.key, this.height = 4});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: const Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: ColoredBox(color: Color(0xFF0A8F3C))),
            Expanded(child: ColoredBox(color: Color(0xFFFCD116))),
            Expanded(child: ColoredBox(color: Color(0xFFDA121A))),
          ]),
        ),
      );
}

/// The one strong block on a screen (a greeting, a summary of where you are): classic blue with white words.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 18)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: kNavy,
          child: Stack(children: [
            Padding(padding: padding, child: child),
            const Positioned(left: 0, right: 0, bottom: 0, child: FlagThread()),
          ]),
        ),
      );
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
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${date!.day}', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: ink, height: 1.1)),
              Text(m[date!.month - 1], style: tt.labelSmall?.copyWith(color: ink, fontWeight: FontWeight.w700)),
            ]),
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
