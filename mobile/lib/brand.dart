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
