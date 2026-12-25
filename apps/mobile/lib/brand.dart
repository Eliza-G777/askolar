import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The Askolar mark: a gold-starred "A" on deep green, like the website logo.
class AskolarMark extends StatelessWidget {
  const AskolarMark({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Askolar',
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: kForest, borderRadius: BorderRadius.circular(size * .28)),
          child: Stack(alignment: Alignment.center, children: [
            Text('A', style: TextStyle(color: Colors.white, fontSize: size * .56, fontWeight: FontWeight.w700, height: 1)),
            Positioned(right: size * .16, top: size * .12, child: Icon(Icons.star, size: size * .24, color: kGold)),
          ]),
        ),
      );
}

/// The woven edge of Ethiopian cotton cloth (tibeb), as on the website: gold diamonds with clay half-diamonds on forest green.
class WeaveStripe extends StatelessWidget {
  const WeaveStripe({super.key, this.height = 5});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: SizedBox(height: height, width: double.infinity, child: const CustomPaint(painter: _Tibeb())));
}

class _Tibeb extends CustomPainter {
  const _Tibeb();
  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, tile = h * 4, paint = Paint();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, paint..color = kForest);
    Path diamond(double x, double r) => Path()..moveTo(x, h / 2 - r)..lineTo(x + r, h / 2)..lineTo(x, h / 2 + r)..lineTo(x - r, h / 2)..close();
    for (double x = 0; x < size.width + tile; x += tile) {
      canvas.drawPath(diamond(x, h * .4), paint..color = kClay);
      canvas.drawPath(diamond(x + tile / 2, h / 2), paint..color = kGold);
      canvas.drawPath(diamond(x + tile / 2, h * .18), paint..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Tibeb old) => false;
}

/// The one dark card on a screen (a greeting, a summary of where you are): deep forest with the woven edge along the bottom.
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 18)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(color: kNight, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [Padding(padding: padding, child: child), const WeaveStripe()])),
      );
}

/// The top of a bottom sheet: a tinted icon tile beside the title and a quiet second line.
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
