import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../sims.dart';
import '../state.dart';
import 'sims_native.dart' show SimReadout, SimSlider;

/// The page every lab shares: a title, a drawing, three readouts, the controls and a note.
class _Frame extends StatelessWidget {
  const _Frame({required this.title, required this.canvas, required this.readouts, required this.controls, required this.note, this.height = 220});
  final String title, note;
  final Widget canvas;
  final List<SimReadout> readouts;
  final List<Widget> controls;
  final double height;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ClipRRect(borderRadius: BorderRadius.circular(18), child: Container(height: height, color: cs.primary.withValues(alpha: .06), child: canvas)),
        const SizedBox(height: 12),
        if (readouts.isNotEmpty) IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: readouts)),
        const SizedBox(height: 10),
        ...controls,
        const SizedBox(height: 12),
        Text(note, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

String _f(double v, [int d = 2]) => v.toStringAsFixed(d);

// ------------------------------------------------------------------ Ohm's law

class OhmPage extends StatefulWidget {
  const OhmPage({super.key, required this.state});
  final AppState state;
  @override
  State<OhmPage> createState() => _OhmPageState();
}

class _OhmPageState extends State<OhmPage> with SingleTickerProviderStateMixin {
  double _v = 9, _r = 30;
  late final Ticker _ticker = createTicker((_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  AppState get _s => widget.state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, m = OhmModel(volts: _v, ohms: _r);
    return _Frame(
      title: _s.t('simOhm'),
      canvas: CustomPaint(painter: _OhmPainter(m, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite),
      readouts: [
        SimReadout(label: _s.t('simCurrent'), value: '${_f(m.amps)} A'),
        SimReadout(label: _s.t('simPower'), value: '${_f(m.watts, 1)} W'),
        SimReadout(label: _s.t('simResistance'), value: '${_f(_r, 0)} Ω'),
      ],
      controls: [
        SimSlider(label: _s.t('simVoltage'), value: _v, min: 1, max: 24, unit: 'V', onChanged: (v) => setState(() => _v = v)),
        SimSlider(label: _s.t('simResistance'), value: _r, min: 1, max: 100, unit: 'Ω', digits: 0, onChanged: (v) => setState(() => _r = v)),
      ],
      note: _s.t('simOhmNote'),
    );
  }
}

class _OhmPainter extends CustomPainter {
  _OhmPainter(this.m, this.ink, this.glow, this.text);
  final OhmModel m;
  final Color ink, glow, text;
  @override
  void paint(Canvas c, Size z) {
    final wire = Paint()..color = text.withValues(alpha: .65)..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    final r = Rect.fromLTWH(40, 40, z.width - 80, z.height - 80);
    final path = Path()..addRect(r);
    c.drawPath(path, wire);
    // the battery on the left wire
    final by = r.center.dy;
    c.drawRect(Rect.fromCenter(center: Offset(r.left, by), width: 26, height: 22), Paint()..color = Colors.white);
    c.drawLine(Offset(r.left - 12, by - 5), Offset(r.left + 12, by - 5), wire..strokeWidth = 5);
    c.drawLine(Offset(r.left - 6, by + 6), Offset(r.left + 6, by + 6), wire..strokeWidth = 3);
    // the bulb on the top wire: bigger glow = more power
    final bulb = Offset(r.center.dx, r.top);
    c.drawCircle(bulb, 14 + 26 * m.brightness, Paint()..color = glow.withValues(alpha: .35 * m.brightness));
    c.drawCircle(bulb, 15, Paint()..color = Color.lerp(Colors.white, glow, m.brightness)!);
    c.drawCircle(bulb, 15, Paint()..color = text..style = PaintingStyle.stroke..strokeWidth = 2);
    // the resistor on the bottom wire
    final res = Rect.fromCenter(center: Offset(r.center.dx, r.bottom), width: 54, height: 18);
    c.drawRect(res, Paint()..color = Colors.white);
    c.drawRect(res, Paint()..color = text..style = PaintingStyle.stroke..strokeWidth = 2);
    // moving dots: faster when the current is larger
    final t = DateTime.now().millisecondsSinceEpoch / 1000.0, perim = 2 * (r.width + r.height);
    final speed = 30 + m.amps * 60;
    for (var i = 0; i < 14; i++) {
      var d = ((i / 14) * perim + t * speed) % perim;
      Offset p;
      if (d < r.width) {
        p = Offset(r.left + d, r.top);
      } else if ((d -= r.width) < r.height) {
        p = Offset(r.right, r.top + d);
      } else if ((d -= r.height) < r.width) {
        p = Offset(r.right - d, r.bottom);
      } else {
        d -= r.width;
        p = Offset(r.left, r.bottom - d);
      }
      c.drawCircle(p, 3.5, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(covariant _OhmPainter old) => true;
}

// ------------------------------------------------------------------ forces and motion

class ForcesPage extends StatefulWidget {
  const ForcesPage({super.key, required this.state});
  final AppState state;
  @override
  State<ForcesPage> createState() => _ForcesPageState();
}

class _ForcesPageState extends State<ForcesPage> with SingleTickerProviderStateMixin {
  double _mass = 5, _push = 30, _fric = .2, _x = 0, _v = 0;
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  AppState get _s => widget.state;
  ForceModel get _m => ForceModel(mass: _mass, push: _push, friction: _fric);

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _tick(Duration d) {
    final dt = ((d - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = d;
    setState(() {
      _v = _m.nextSpeed(_v, dt);
      _x += _v * dt;
      if (_x > 60) { _x = 0; _v = 0; }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, m = _m;
    return _Frame(
      height: 170,
      title: _s.t('simForces'),
      canvas: CustomPaint(painter: _ForcePainter(_x / 60, _mass, m.net > 0, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite),
      readouts: [
        SimReadout(label: _s.t('simAccel'), value: '${_f(m.net > 0 ? m.acceleration : 0)} m/s²'),
        SimReadout(label: _s.t('simSpeedNow'), value: '${_f(_v, 1)} m/s'),
        SimReadout(label: _s.t('simFrictionForce'), value: '${_f(m.frictionForce, 1)} N'),
      ],
      controls: [
        SimSlider(label: _s.t('simMass'), value: _mass, min: 1, max: 20, unit: 'kg', onChanged: (v) => setState(() { _mass = v; _v = 0; })),
        SimSlider(label: _s.t('simPush'), value: _push, min: 0, max: 100, unit: 'N', digits: 0, onChanged: (v) => setState(() => _push = v)),
        SimSlider(label: _s.t('simFriction'), value: _fric, min: 0, max: .6, unit: '', onChanged: (v) => setState(() => _fric = v)),
        OutlinedButton.icon(onPressed: () => setState(() { _x = 0; _v = 0; }), icon: const Icon(Icons.restart_alt), label: Text(_s.t('simReset'))),
      ],
      note: _s.t('simForcesNote'),
    );
  }
}

class _ForcePainter extends CustomPainter {
  _ForcePainter(this.at, this.mass, this.moving, this.ink, this.accent, this.text);
  final double at, mass;
  final bool moving;
  final Color ink, accent, text;
  @override
  void paint(Canvas c, Size z) {
    final ground = z.height - 40;
    c.drawLine(Offset(10, ground), Offset(z.width - 10, ground), Paint()..color = text.withValues(alpha: .5)..strokeWidth = 3);
    final side = 28 + mass * 1.6, x = 20 + at * (z.width - 60 - side);
    final box = Rect.fromLTWH(x, ground - side, side, side);
    c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(6)), Paint()..color = ink);
    // the push arrow, longer for a bigger push
    if (moving) c.drawLine(Offset(x - 6, ground - side / 2), Offset(x - 28, ground - side / 2), Paint()..color = accent..strokeWidth = 5..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _ForcePainter old) => true;
}

// ------------------------------------------------------------------ unit circle

class UnitCirclePage extends StatefulWidget {
  const UnitCirclePage({super.key, required this.state});
  final AppState state;
  @override
  State<UnitCirclePage> createState() => _UnitCirclePageState();
}

class _UnitCirclePageState extends State<UnitCirclePage> {
  double _deg = 40;
  AppState get _s => widget.state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, m = AngleModel(_deg);
    return _Frame(
      title: _s.t('simUnitCircle'),
      canvas: CustomPaint(painter: _CirclePainter(m, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite),
      readouts: [
        SimReadout(label: _s.t('simSine'), value: _f(m.sine)),
        SimReadout(label: _s.t('simCosine'), value: _f(m.cosine)),
        SimReadout(label: _s.t('simTangent'), value: m.tangent == null ? '–' : _f(m.tangent!.clamp(-99, 99))),
      ],
      controls: [SimSlider(label: _s.t('simAngle'), value: _deg, min: 0, max: 360, unit: '°', digits: 0, onChanged: (v) => setState(() => _deg = v))],
      note: _s.t('simCircleNote'),
    );
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter(this.m, this.ink, this.accent, this.text);
  final AngleModel m;
  final Color ink, accent, text;
  @override
  void paint(Canvas c, Size z) {
    final cen = Offset(90, z.height / 2), r = 66.0;
    final thin = Paint()..color = text.withValues(alpha: .3)..style = PaintingStyle.stroke..strokeWidth = 1.5;
    c.drawCircle(cen, r, thin);
    c.drawLine(Offset(cen.dx - r - 8, cen.dy), Offset(cen.dx + r + 8, cen.dy), thin);
    c.drawLine(Offset(cen.dx, cen.dy - r - 8), Offset(cen.dx, cen.dy + r + 8), thin);
    final p = Offset(cen.dx + r * m.cosine, cen.dy - r * m.sine);
    c.drawLine(cen, p, Paint()..color = text..strokeWidth = 2.5);
    c.drawLine(p, Offset(p.dx, cen.dy), Paint()..color = accent..strokeWidth = 3); // sine
    c.drawLine(Offset(cen.dx, cen.dy), Offset(p.dx, cen.dy), Paint()..color = ink..strokeWidth = 3); // cosine
    c.drawCircle(p, 6, Paint()..color = accent);
    // the sine wave to the right, traced up to the current angle
    final x0 = 190.0, w = z.width - x0 - 12;
    c.drawLine(Offset(x0, cen.dy), Offset(x0 + w, cen.dy), thin);
    final wave = Path();
    for (var d = 0; d <= m.degrees; d += 3) {
      final x = x0 + w * d / 360, y = cen.dy - r * math.sin(d * math.pi / 180);
      d == 0 ? wave.moveTo(x, y) : wave.lineTo(x, y);
    }
    c.drawPath(wave, Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 3);
    final px = x0 + w * m.degrees / 360;
    c.drawLine(p, Offset(px, p.dy), Paint()..color = accent.withValues(alpha: .4)..strokeWidth = 1);
    c.drawCircle(Offset(px, p.dy), 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _CirclePainter old) => true;
}

// ------------------------------------------------------------------ two dice

class DicePage extends StatefulWidget {
  const DicePage({super.key, required this.state, this.dice});
  final AppState state;
  final DiceModel? dice;
  @override
  State<DicePage> createState() => _DicePageState();
}

class _DicePageState extends State<DicePage> {
  late final DiceModel _d = widget.dice ?? DiceModel();
  AppState get _s => widget.state;
  static const _faces = ['', '\u2680', '\u2681', '\u2682', '\u2683', '\u2684', '\u2685'];

  void _roll(int n) {
    HapticFeedback.selectionClick();
    setState(() => _d.roll(n));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    final top = [for (var s = 2; s <= 12; s++) math.max(DiceModel.chanceOf(s), _d.seen(s))].reduce(math.max);
    return _Frame(
      height: 210,
      title: _s.t('simDice'),
      canvas: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('${_faces[_d.a]} ${_faces[_d.b]}', style: const TextStyle(fontSize: 54, height: 1.1)),
        Text(_d.rolls == 0 ? _s.t('simRollFirst') : '${_d.a} + ${_d.b} = ${_d.a + _d.b}', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
        const SizedBox(height: 8),
        SizedBox(
          height: 84,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var sum = 2; sum <= 12; sum++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Stack(alignment: Alignment.bottomCenter, children: [
                    // the true chance, as a faint bar behind
                    FractionallySizedBox(heightFactor: top == 0 ? 0 : DiceModel.chanceOf(sum) / top, child: Container(color: cs.secondary.withValues(alpha: .25))),
                    FractionallySizedBox(heightFactor: top == 0 ? 0 : _d.seen(sum) / top, child: Container(color: cs.primary)),
                  ]),
                ),
              ),
          ]),
        ),
        Row(children: [for (var sum = 2; sum <= 12; sum++) Expanded(child: Text('$sum', textAlign: TextAlign.center, style: tt.labelSmall))]),
      ]),
      readouts: [
        SimReadout(label: _s.t('simRolls'), value: '${_d.rolls}'),
        SimReadout(label: _s.t('simSeven'), value: _d.rolls == 0 ? '–' : '${(_d.seen(7) * 100).round()}%'),
        SimReadout(label: _s.t('simSevenTrue'), value: '${(DiceModel.chanceOf(7) * 100).round()}%'),
      ],
      controls: [
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () => _roll(1), icon: const Icon(Icons.casino_outlined), label: Text(_s.t('simRoll')))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton.tonal(onPressed: () => _roll(100), child: Text('${_s.t('simRoll')} ×100'))),
          const SizedBox(width: 8),
          IconButton.outlined(tooltip: _s.t('simReset'), onPressed: () => setState(_d.clear), icon: const Icon(Icons.restart_alt)),
        ]),
      ],
      note: _s.t('simDiceNote'),
    );
  }
}

// ------------------------------------------------------------------ pH

class PhPage extends StatefulWidget {
  const PhPage({super.key, required this.state});
  final AppState state;
  @override
  State<PhPage> createState() => _PhPageState();
}

class _PhPageState extends State<PhPage> {
  double _ph = 7;
  AppState get _s => widget.state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, m = PhModel(_ph);
    final col = Color(0xFF000000 | m.indicator);
    final litmus = m.litmus == 'red' ? const Color(0xFFD32F2F) : const Color(0xFF1976D2);
    Widget swatch(String label, Color c) => Expanded(
          child: Column(children: [
            Container(height: 64, margin: const EdgeInsets.symmetric(horizontal: 6), decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14))),
            const SizedBox(height: 6),
            Text(label, style: tt.labelMedium, textAlign: TextAlign.center),
          ]),
        );
    return _Frame(
      height: 160,
      title: _s.t('simPh'),
      canvas: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(children: [swatch(_s.t('simIndicator'), col), swatch(_s.t('simLitmus'), litmus)]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Stack(children: [
              Container(height: 12, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFE53935), Color(0xFFFDD835), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF6A1B9A)]))),
              Positioned(left: (_ph / 14) * (MediaQuery.sizeOf(context).width - 60), top: 0, bottom: 0, child: Container(width: 4, color: cs.onSurface)),
            ]),
          ),
        ]),
      ),
      readouts: [
        SimReadout(label: _s.t('simPh'), value: _f(_ph, 1)),
        SimReadout(label: _s.t('simIs'), value: _s.t('sim_${m.kind}')),
        SimReadout(label: _s.t('simHydrogen'), value: m.hydrogen.toStringAsExponential(1)),
      ],
      controls: [SimSlider(label: _s.t('simPh'), value: _ph, min: 0, max: 14, unit: '', onChanged: (v) => setState(() => _ph = v))],
      note: _s.t('simPhNote'),
    );
  }
}

// ------------------------------------------------------------------ graph transformer

class GraphPage extends StatefulWidget {
  const GraphPage({super.key, required this.state});
  final AppState state;
  @override
  State<GraphPage> createState() => _GraphPageState();
}

class _GraphPageState extends State<GraphPage> {
  BaseCurve _base = BaseCurve.square;
  double _a = 1, _b = 1, _h = 0, _k = 0;
  AppState get _s => widget.state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final m = CurveModel(base: _base, a: _a, b: _b, h: _h, k: _k);
    return _Frame(
      height: 240,
      title: _s.t('simGraph'),
      canvas: CustomPaint(painter: _GraphPainter(m, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite),
      readouts: const [],
      controls: [
        SegmentedButton<BaseCurve>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: BaseCurve.square, label: Text('x²')),
            ButtonSegment(value: BaseCurve.absolute, label: Text('|x|')),
            ButtonSegment(value: BaseCurve.sine, label: Text('sin')),
            ButtonSegment(value: BaseCurve.cube, label: Text('x³')),
          ],
          selected: {_base},
          onSelectionChanged: (v) => setState(() => _base = v.first),
        ),
        const SizedBox(height: 6),
        SimSlider(label: _s.t('simStretch'), value: _a, min: -3, max: 3, unit: '', onChanged: (v) => setState(() => _a = v)),
        SimSlider(label: _s.t('simSquash'), value: _b, min: .25, max: 3, unit: '', onChanged: (v) => setState(() => _b = v)),
        SimSlider(label: _s.t('simSlide'), value: _h, min: -4, max: 4, unit: '', onChanged: (v) => setState(() => _h = v)),
        SimSlider(label: _s.t('simUp'), value: _k, min: -4, max: 4, unit: '', onChanged: (v) => setState(() => _k = v)),
      ],
      note: _s.t('simGraphNote'),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter(this.m, this.ink, this.accent, this.text);
  final CurveModel m;
  final Color ink, accent, text;
  @override
  void paint(Canvas c, Size z) {
    const range = 5.0;
    Offset pt(double x, double y) => Offset(z.width / 2 + x / range * z.width / 2, z.height / 2 - y / range * z.height / 2);
    final grid = Paint()..color = text.withValues(alpha: .12)..strokeWidth = 1;
    for (var i = -5; i <= 5; i++) {
      c.drawLine(pt(i.toDouble(), -range), pt(i.toDouble(), range), grid);
      c.drawLine(pt(-range, i.toDouble()), pt(range, i.toDouble()), grid);
    }
    final axis = Paint()..color = text.withValues(alpha: .5)..strokeWidth = 2;
    c.drawLine(pt(-range, 0), pt(range, 0), axis);
    c.drawLine(pt(0, -range), pt(0, range), axis);
    Path curve(double Function(double) f) {
      final p = Path();
      var pen = false;
      for (var i = 0; i <= 200; i++) {
        final x = -range + 2 * range * i / 200, y = f(x);
        if (y.abs() > range * 1.6) { pen = false; continue; }
        final o = pt(x, y);
        pen ? p.lineTo(o.dx, o.dy) : p.moveTo(o.dx, o.dy);
        pen = true;
      }
      return p;
    }
    c.drawPath(curve((x) => CurveModel.f(m.base, x)), Paint()..color = text.withValues(alpha: .3)..style = PaintingStyle.stroke..strokeWidth = 2);
    c.drawPath(curve(m.y), Paint()..color = accent..style = PaintingStyle.stroke..strokeWidth = 3.5..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) => true;
}

// ------------------------------------------------------------------ predators and prey

class PredatorPreyPage extends StatefulWidget {
  const PredatorPreyPage({super.key, required this.state});
  final AppState state;
  @override
  State<PredatorPreyPage> createState() => _PredatorPreyPageState();
}

class _PredatorPreyPageState extends State<PredatorPreyPage> with SingleTickerProviderStateMixin {
  final PredatorPreyModel _m = PredatorPreyModel();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  bool _running = true;
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  void _tick(Duration d) {
    final dt = ((d - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = d;
    if (_running) setState(() => _m.step(dt * 1.5));
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _Frame(
      title: _s.t('simPredator'),
      canvas: CustomPaint(painter: _PopPainter(_m.history, cs.primary, cs.error, cs.onSurface), size: Size.infinite),
      readouts: [
        SimReadout(label: _s.t('simPrey'), value: _f(_m.prey, 0)),
        SimReadout(label: _s.t('simPredators'), value: _f(_m.predators, 0)),
        SimReadout(label: _s.t('simBirth'), value: _f(_m.birth, 1)),
      ],
      controls: [
        SimSlider(label: _s.t('simBirth'), value: _m.birth, min: .4, max: 1.6, unit: '', onChanged: (v) => setState(() => _m.birth = v)),
        SimSlider(label: _s.t('simEating'), value: _m.eating * 100, min: 1, max: 4, unit: '', onChanged: (v) => setState(() => _m.eating = v / 100)),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () => setState(() => _running = !_running), icon: Icon(_running ? Icons.pause : Icons.play_arrow), label: Text(_s.t(_running ? 'simPause' : 'simPlay')))),
          const SizedBox(width: 10),
          OutlinedButton.icon(onPressed: () => setState(_m.reset), icon: const Icon(Icons.restart_alt), label: Text(_s.t('simReset'))),
        ]),
      ],
      note: _s.t('simPredatorNote'),
    );
  }
}

class _PopPainter extends CustomPainter {
  _PopPainter(this.h, this.prey, this.pred, this.text);
  final List<(double, double)> h;
  final Color prey, pred, text;
  @override
  void paint(Canvas c, Size z) {
    c.drawLine(Offset(8, z.height - 8), Offset(z.width - 8, z.height - 8), Paint()..color = text.withValues(alpha: .3)..strokeWidth = 1.5);
    if (h.length < 2) return;
    final top = h.map((e) => math.max(e.$1, e.$2)).reduce(math.max) * 1.15 + 1;
    Path line(double Function((double, double)) pick) {
      final p = Path();
      for (var i = 0; i < h.length; i++) {
        final x = 8 + (z.width - 16) * i / 399, y = z.height - 8 - (z.height - 24) * pick(h[i]) / top;
        i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
      }
      return p;
    }
    final st = Paint()..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    c.drawPath(line((e) => e.$1), st..color = prey);
    c.drawPath(line((e) => e.$2), st..color = pred);
  }

  @override
  bool shouldRepaint(covariant _PopPainter old) => true;
}

// ------------------------------------------------------------------ titration

class TitrationPage extends StatefulWidget {
  const TitrationPage({super.key, required this.state});
  final AppState state;
  @override
  State<TitrationPage> createState() => _TitrationPageState();
}

class _TitrationPageState extends State<TitrationPage> {
  double _ml = 0;
  AppState get _s => widget.state;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, m = TitrationModel(_ml);
    return _Frame(
      height: 230,
      title: _s.t('simTitration'),
      canvas: Row(children: [
        Container(width: 90, margin: const EdgeInsets.all(14), decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: m.pink ? const Color(0xFFEC407A).withValues(alpha: .75) : Colors.white.withValues(alpha: .8), border: Border.all(color: cs.outline))),
        Expanded(child: CustomPaint(painter: _TitrationPainter(m, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite)),
      ]),
      readouts: [
        SimReadout(label: _s.t('simPh'), value: _f(m.ph, 1)),
        SimReadout(label: _s.t('simVolume'), value: '${_f(_ml, 1)} mL'),
        SimReadout(label: _s.t('simFlask'), value: m.atEndpoint ? _s.t('simEndpoint') : m.pink ? _s.t('simPink') : _s.t('simClear')),
      ],
      controls: [SimSlider(label: _s.t('simVolume'), value: _ml, min: 0, max: 50, unit: 'mL', onChanged: (v) => setState(() => _ml = v))],
      note: _s.t('simTitrationNote'),
    );
  }
}

class _TitrationPainter extends CustomPainter {
  _TitrationPainter(this.m, this.ink, this.accent, this.text);
  final TitrationModel m;
  final Color ink, accent, text;
  @override
  void paint(Canvas c, Size z) {
    Offset pt(double ml, double ph) => Offset(10 + (z.width - 20) * ml / 50, z.height - 12 - (z.height - 24) * ph / 14);
    c.drawLine(Offset(10, z.height - 12), Offset(z.width - 10, z.height - 12), Paint()..color = text.withValues(alpha: .3)..strokeWidth = 1.5);
    final p = Path();
    for (var i = 0; i <= 100; i++) {
      final ml = 50 * i / 100, o = pt(ml, TitrationModel(ml).ph);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    c.drawPath(p, Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 3);
    c.drawCircle(pt(m.baseMl, m.ph), 7, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _TitrationPainter old) => true;
}

// ------------------------------------------------------------------ balancing equations

class BalancePage extends StatefulWidget {
  const BalancePage({super.key, required this.state});
  final AppState state;
  @override
  State<BalancePage> createState() => _BalancePageState();
}

class _BalancePageState extends State<BalancePage> {
  final _puzzles = EquationPuzzle.all();
  int _i = 0;
  AppState get _s => widget.state;
  EquationPuzzle get _p => _puzzles[_i];

  Widget _chip(int idx) {
    final sp = _p.species[idx], cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: cs.primary.withValues(alpha: .08), borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(visualDensity: VisualDensity.compact, tooltip: '-', onPressed: () => setState(() => _p.bump(idx, -1)), icon: const Icon(Icons.remove_circle_outline)),
        Text('${_p.coeff[idx]}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        IconButton(visualDensity: VisualDensity.compact, tooltip: '+', onPressed: () => setState(() => _p.bump(idx, 1)), icon: const Icon(Icons.add_circle_outline)),
        Text(sp.formula, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _counts(String title, Map<String, int> m, Map<String, int> other) {
    final tt = Theme.of(context).textTheme, cs = Theme.of(context).colorScheme;
    final keys = {...m.keys, ...other.keys}.toList()..sort();
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
        for (final k in keys)
          Text('$k: ${m[k] ?? 0}', style: tt.bodyMedium?.copyWith(color: (m[k] ?? 0) == (other[k] ?? 0) ? cs.primary : cs.error, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, p = _p, l = p.count(true), r = p.count(false);
    final leftIdx = [for (var k = 0; k < p.species.length; k++) if (p.species[k].left) k];
    final rightIdx = [for (var k = 0; k < p.species.length; k++) if (!p.species[k].left) k];
    return Scaffold(
      appBar: AppBar(title: Text(_s.t('simBalance'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(_s.t('simBalanceHint'), style: tt.bodyMedium),
        const SizedBox(height: 12),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
          for (var n = 0; n < leftIdx.length; n++) ...[if (n > 0) const Text('+', style: TextStyle(fontSize: 22)), _chip(leftIdx[n])],
          const Icon(Icons.arrow_forward),
          for (var n = 0; n < rightIdx.length; n++) ...[if (n > 0) const Text('+', style: TextStyle(fontSize: 22)), _chip(rightIdx[n])],
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [_counts(_s.t('simLeft'), l, r), _counts(_s.t('simRight'), r, l)]),
        const SizedBox(height: 14),
        InfoBox(
          title: p.balanced ? _s.t('simBalanced') : _s.t('simNotYet'),
          icon: p.balanced ? Icons.check_circle : Icons.balance,
          color: p.balanced ? cs.primary : null,
          child: Text(_s.t(p.balanced ? 'simBalancedNote' : 'simNotYetNote')),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () => setState(() => _i = (_i + 1) % _puzzles.length), icon: const Icon(Icons.skip_next), label: Text(_s.t('simNext')))),
          const SizedBox(width: 10),
          OutlinedButton.icon(onPressed: () => setState(() => p.coeff.fillRange(0, p.coeff.length, 1)), icon: const Icon(Icons.restart_alt), label: Text(_s.t('simReset'))),
        ]),
      ]),
    );
  }
}
