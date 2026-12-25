import 'package:material_ui/material_ui.dart';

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
          decoration: BoxDecoration(color: const Color(0xFF0F5A3D), borderRadius: BorderRadius.circular(size * .28)),
          child: Stack(alignment: Alignment.center, children: [
            Text('A', style: TextStyle(color: Colors.white, fontSize: size * .56, fontWeight: FontWeight.w800, height: 1)),
            Positioned(right: size * .16, top: size * .12, child: Icon(Icons.star, size: size * .24, color: const Color(0xFFE3A72F))),
          ]),
        ),
      );
}

/// The thin green, gold and clay stripe the website puts under its header.
class WeaveStripe extends StatelessWidget {
  const WeaveStripe({super.key, this.height = 4});
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(height: height, child: const Row(children: [
          Expanded(flex: 34, child: ColoredBox(color: Color(0xFF0F5A3D), child: SizedBox.expand())),
          Expanded(flex: 33, child: ColoredBox(color: Color(0xFFE3A72F), child: SizedBox.expand())),
          Expanded(flex: 33, child: ColoredBox(color: Color(0xFFB5452F), child: SizedBox.expand())),
        ])),
      );
}

/// The top of a bottom sheet: a tinted icon tile beside the title and a quiet second line.
class SheetHeader extends StatelessWidget {
  const SheetHeader({super.key, required this.icon, required this.title, this.subtitle = '', this.color});
  final IconData icon;
  final String title, subtitle;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, c = color ?? cs.primary;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 48, height: 48,
        decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(15)),
        child: Icon(icon, color: c, size: 26),
      ),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.2)),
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
    final cs = Theme.of(context).colorScheme, c = color ?? cs.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.withValues(alpha: .08), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.withValues(alpha: .18))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[Icon(icon, size: 18, color: c), const SizedBox(width: 6)],
          Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        child,
      ]),
    );
  }
}
