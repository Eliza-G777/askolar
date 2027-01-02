import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../brand.dart';
import '../sims.dart';
import '../state.dart';

/// Lets a lab that runs in the app offer the website's guided investigation of the same lab.
class LabGuide extends InheritedWidget {
  const LabGuide({super.key, required this.open, required this.label, required super.child});
  final VoidCallback? open;
  final String label;
  @override
  bool updateShouldNotify(LabGuide old) => open != old.open || label != old.label;
}

/// The top bar of a lab: its name, and Investigate when the guide can be opened.
AppBar labBar(BuildContext context, String title) {
  final guide = context.dependOnInheritedWidgetOfExactType<LabGuide>();
  final open = guide?.open;
  return AppBar(
    title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, height: 1.1)),
    actions: [
      if (open != null) TextButton.icon(key: const Key('lab-guide'), onPressed: open, icon: const Icon(Icons.science_outlined, size: 18), label: Text(guide!.label)),
    ],
  );
}

Widget _planetPicker(AppState s, Planet value, void Function(Planet) onChanged) => SegmentedButton<Planet>(
      showSelectedIcon: false,
      segments: [for (final p in Planet.values) ButtonSegment(value: p, label: Text(s.t('planet_${p.name}'), maxLines: 1, overflow: TextOverflow.ellipsis))],
      selected: {value},
      onSelectionChanged: (v) { HapticFeedback.selectionClick(); onChanged(v.first); },
    );

class SimSlider extends StatelessWidget {
  const SimSlider({super.key, required this.label, required this.value, required this.min, required this.max, required this.unit, required this.onChanged, this.digits = 1});
  final String label, unit;
  final double value, min, max;
  final int digits;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))), Text('${value.toStringAsFixed(digits)} $unit', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700))]),
        Slider(value: value, min: min, max: max, onChanged: onChanged),
      ]);
}

class SimReadout extends StatelessWidget {
  const SimReadout({super.key, required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(color: cs.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(value, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)), Text(label, style: tt.bodySmall, textAlign: TextAlign.center, maxLines: 2)]),
      ),
    );
  }
}

// ---------------------------------------------------------------- pendulum

/// The pendulum lab, running in the app: change the length, the starting angle and the planet, and watch the energy trade places.
class PendulumPage extends StatefulWidget {
  const PendulumPage({super.key, required this.state});
  final AppState state;
  @override
  State<PendulumPage> createState() => _PendulumPageState();
}

class _PendulumPageState extends State<PendulumPage> with SingleTickerProviderStateMixin {
  double _length = 1.5, _angle = 40;
  Planet _planet = Planet.earth;
  late PendulumModel _m = PendulumModel(length: _length, gravity: gravityOf(_planet), startDeg: _angle);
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
    final dt = ((d - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = d;
    if (_running) setState(() => _m.step(dt));
  }

  void _rebuild() => setState(() => _m = PendulumModel(length: _length, gravity: gravityOf(_planet), startDeg: _angle));

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: labBar(context, _s.t('simPendulum')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 250,
            color: cs.primary.withValues(alpha: .06),
            child: Semantics(label: _s.t('simPendulum'), child: CustomPaint(painter: _PendulumPainter(_m, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite)),
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SimReadout(label: _s.t('simPeriod'), value: '${_m.smallAnglePeriod.toStringAsFixed(2)} s'),
          SimReadout(label: _s.t('simKinetic'), value: '${(_m.kineticFraction * 100).round()}%'),
          SimReadout(label: _s.t('simPotential'), value: '${(_m.potentialFraction * 100).round()}%'),
        ])),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(height: 12, child: Row(children: [
            Expanded(flex: (_m.kineticFraction * 1000).round().clamp(1, 999), child: ColoredBox(color: cs.primary, child: const SizedBox.expand())),
            Expanded(flex: (_m.potentialFraction * 1000).round().clamp(1, 999), child: ColoredBox(color: cs.secondary, child: const SizedBox.expand())),
          ])),
        ),
        const SizedBox(height: 14),
        SimSlider(label: _s.t('simLength'), value: _length, min: .5, max: 3, unit: 'm', onChanged: (v) { _length = v; _rebuild(); }),
        SimSlider(label: _s.t('simAngle'), value: _angle, min: 5, max: 80, unit: '°', digits: 0, onChanged: (v) { _angle = v; _rebuild(); }),
        const SizedBox(height: 4),
        _planetPicker(_s, _planet, (p) { _planet = p; _rebuild(); }),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () => setState(() => _running = !_running), icon: Icon(_running ? Icons.pause : Icons.play_arrow), label: Text(_s.t(_running ? 'simPause' : 'simPlay')))),
          const SizedBox(width: 10),
          OutlinedButton.icon(onPressed: () => setState(_m.reset), icon: const Icon(Icons.restart_alt), label: Text(_s.t('simReset'))),
        ]),
        const SizedBox(height: 12),
        Text(_s.t('simPendulumNote'), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

class _PendulumPainter extends CustomPainter {
  _PendulumPainter(this.m, this.ink, this.accent, this.text);
  final PendulumModel m;
  final Color ink, accent, text;
  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width / 2, 24), scale = (size.height - 70) / 3.1, len = m.length * scale;
    final bob = pivot + Offset(len * math.sin(m.angle), len * math.cos(m.angle));
    canvas.drawLine(Offset(pivot.dx - 40, pivot.dy), Offset(pivot.dx + 40, pivot.dy), Paint()..color = text.withValues(alpha: .5)..strokeWidth = 4..strokeCap = StrokeCap.round);
    // the arc the bob can travel, faint
    final arc = Paint()..color = ink.withValues(alpha: .18)..style = PaintingStyle.stroke..strokeWidth = 2;
    canvas.drawArc(Rect.fromCircle(center: pivot, radius: len), math.pi / 2 - m.startRad, 2 * m.startRad, false, arc);
    canvas.drawLine(pivot, bob, Paint()..color = text.withValues(alpha: .7)..strokeWidth = 2.5);
    canvas.drawCircle(bob + const Offset(2, 3), 17, Paint()..color = Colors.black.withValues(alpha: .15));
    canvas.drawCircle(bob, 17, Paint()..color = Color.lerp(ink, accent, m.potentialFraction)!);
    canvas.drawCircle(pivot, 5, Paint()..color = text);
  }

  @override
  bool shouldRepaint(covariant _PendulumPainter old) => true;
}

// -------------------------------------------------------------- projectile

/// The projectile lab, running in the app: pick the speed, the angle and the planet, fire, and read the range, height and time.
class ProjectilePage extends StatefulWidget {
  const ProjectilePage({super.key, required this.state});
  final AppState state;
  @override
  State<ProjectilePage> createState() => _ProjectilePageState();
}

class _ProjectilePageState extends State<ProjectilePage> with SingleTickerProviderStateMixin {
  double _speed = 20, _angle = 45;
  Planet _planet = Planet.earth;
  late final Ticker _ticker = createTicker(_tick);
  double _t = 0;
  bool _flying = false;
  final List<ProjectileModel> _shots = [];
  Duration _last = Duration.zero;
  AppState get _s => widget.state;
  ProjectileModel get _now => ProjectileModel(speed: _speed, angleDeg: _angle, gravity: gravityOf(_planet));

  void _tick(Duration d) {
    final dt = ((d - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = d;
    if (!_flying) return;
    setState(() {
      _t += dt;
      if (_t >= _now.flightTime) { _t = _now.flightTime; _flying = false; }
    });
  }

  void _fire() {
    HapticFeedback.mediumImpact();
    setState(() { _t = 0; _flying = true; _shots.insert(0, _now); if (_shots.length > 5) _shots.removeLast(); });
  }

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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme, tt = Theme.of(context).textTheme, m = _now;
    return Scaffold(
      appBar: labBar(context, _s.t('simProjectile')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 230,
            color: cs.primary.withValues(alpha: .06),
            child: Semantics(label: _s.t('simProjectile'), child: CustomPaint(painter: _ProjectilePainter(m, _shots, _t, cs.primary, cs.secondary, cs.onSurface), size: Size.infinite)),
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SimReadout(label: _s.t('simRange'), value: '${m.range.toStringAsFixed(1)} m'),
          SimReadout(label: _s.t('simHeight'), value: '${m.maxHeight.toStringAsFixed(1)} m'),
          SimReadout(label: _s.t('simTime'), value: '${m.flightTime.toStringAsFixed(2)} s'),
        ])),
        const SizedBox(height: 12),
        SimSlider(label: _s.t('simSpeed'), value: _speed, min: 5, max: 50, unit: 'm/s', onChanged: (v) => setState(() => _speed = v)),
        SimSlider(label: _s.t('simAngle'), value: _angle, min: 5, max: 85, unit: '°', digits: 0, onChanged: (v) => setState(() => _angle = v)),
        _planetPicker(_s, _planet, (p) => setState(() => _planet = p)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: _flying ? null : _fire, icon: const Icon(Icons.rocket_launch_outlined), label: Text(_s.t('simFire')))),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton.icon(onPressed: _shots.isEmpty ? null : () => setState(() { _shots.clear(); _t = 0; _flying = false; }), icon: const Icon(Icons.delete_outline), label: Text(_s.t('simClear')))),
        ]),
        if (_shots.isNotEmpty) ...[
          const SizedBox(height: 14),
          InfoBox(title: _s.t('simLog'), icon: Icons.list_alt, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final sh in _shots)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('${sh.speed.toStringAsFixed(0)} m/s · ${sh.angleDeg.toStringAsFixed(0)}° · ${_s.t('planet_${Planet.values.firstWhere((p) => gravityOf(p) == sh.gravity).name}')}  →  ${sh.range.toStringAsFixed(1)} m', style: tt.bodySmall),
              ),
          ])),
        ],
        const SizedBox(height: 12),
        Text(_s.t('simProjectileNote'), style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ]),
    );
  }
}

class _ProjectilePainter extends CustomPainter {
  _ProjectilePainter(this.m, this.shots, this.t, this.ink, this.accent, this.text);
  final ProjectileModel m;
  final List<ProjectileModel> shots;
  final double t;
  final Color ink, accent, text;
  @override
  void paint(Canvas canvas, Size size) {
    const pad = 20.0;
    final all = [m, ...shots];
    final maxX = math.max(10.0, all.map((x) => x.range).reduce(math.max)) * 1.08, maxY = math.max(5.0, all.map((x) => x.maxHeight).reduce(math.max)) * 1.25;
    final sx = (size.width - 2 * pad) / maxX, sy = (size.height - 2 * pad) / maxY, k = math.min(sx, sy);
    Offset p(double x, double y) => Offset(pad + x * k, size.height - pad - y * k);
    canvas.drawLine(p(0, 0), p(maxX, 0), Paint()..color = text.withValues(alpha: .5)..strokeWidth = 3);
    Path trail(ProjectileModel s, double upTo) {
      final path = Path()..moveTo(p(0, 0).dx, p(0, 0).dy);
      for (var i = 1; i <= 60; i++) {
        final (x, y) = s.at(upTo * i / 60);
        path.lineTo(p(x, y).dx, p(x, y).dy);
      }
      return path;
    }
    // earlier shots, faint
    for (final s in shots) {
      canvas.drawPath(trail(s, s.flightTime), Paint()..color = accent.withValues(alpha: .35)..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    // the shot that would be fired now: a dotted preview
    final preview = trail(m, m.flightTime);
    for (final mt in preview.computeMetrics()) {
      var d = 0.0;
      while (d < mt.length) { canvas.drawPath(mt.extractPath(d, math.min(d + 5, mt.length)), Paint()..color = ink.withValues(alpha: .45)..style = PaintingStyle.stroke..strokeWidth = 2); d += 11; }
    }
    if (t > 0) {
      final (x, y) = m.at(t);
      canvas.drawPath(trail(m, t), Paint()..color = ink..style = PaintingStyle.stroke..strokeWidth = 3);
      canvas.drawCircle(p(x, y), 9, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(covariant _ProjectilePainter old) => true;
}
