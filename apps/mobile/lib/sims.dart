import 'dart:convert';
import 'dart:math' as math;

/// One simulation from the website's catalogue (a copy ships inside the app).
class Sim {
  const Sim({required this.id, required this.subject, required this.title, this.level = '', this.blurb = '', this.words = const {}, this.studio = 0});
  final String id, subject, title, level, blurb;

  /// Its place among the project studios, from 1; 0 for a lab.
  final int studio;

  /// The title and the description in the other languages: 'am' and 'om', each with 'title' and 'blurb'.
  final Map<String, Map<String, String>> words;
  factory Sim.fromJson(Map<String, dynamic> j) => Sim(id: '${j['id']}', subject: '${j['subject'] ?? ''}', title: '${j['title'] ?? ''}', level: '${j['level'] ?? ''}', blurb: '${j['blurb'] ?? ''}', studio: (j['studio'] as num?)?.toInt() ?? 0, words: {
        for (final l in const ['am', 'om'])
          if (j[l] is Map) l: {for (final e in (j[l] as Map).entries) '${e.key}': '${e.value}'},
      });

  /// In the language of the app ('en', 'am' or 'om'); English where the list has no translation.
  String titleIn(String lang) => words[lang]?['title'] ?? title;
  String blurbIn(String lang) => words[lang]?['blurb'] ?? blurb;

  /// "Grade 9–10" in the language of the app; anything written another way stays as it is.
  String levelIn(String lang) {
    final m = lang == 'en' ? null : RegExp(r'^Grade (\d+)(?:[–-](\d+)|(\+))?$').firstMatch(level);
    if (m == null) return level;
    final a = m[1]!, b = m[2], up = m[3] != null;
    if (lang == 'om') return up ? 'Kutaa $a fi isaa ol' : b == null ? 'Kutaa $a' : 'Kutaa $a–$b';
    return up ? '$aኛ ክፍልና ከዚያ በላይ' : b == null ? '$aኛ ክፍል' : 'ከ$aኛ–$bኛ ክፍል';
  }

  /// Finds a lab by its English words or by the words shown.
  bool matches(String q, String lang) => q.isEmpty || '$title $blurb ${titleIn(lang)} ${blurbIn(lang)}'.toLowerCase().contains(q);

  /// The simulations that also run inside the app, with no internet.
  static const nativeIds = {
    'pendulum-energy', 'projectile-motion', 'ohms-law', 'forces-motion', 'unit-circle', 'dice-probability', 'ph-scale', 'graph-transformer', 'predator-prey', 'titration-lab', 'balance-equations',
  };
  bool get native => nativeIds.contains(id);
}

List<Sim> parseSims(String json) => [for (final r in jsonDecode(json) as List) Sim.fromJson((r as Map).cast<String, dynamic>())];

const subjectKeys = ['physics', 'chemistry', 'biology', 'math'];

/// Gravity (m/s²) of the three places the website's labs offer.
enum Planet { earth, moon, mars }

double gravityOf(Planet p) => switch (p) { Planet.earth => 9.81, Planet.moon => 1.62, Planet.mars => 3.71 };

/// A pendulum: an angle and an angular velocity, stepped forward in time with the real equation (not the small-angle shortcut),
/// so a large swing is slower than a small one, as in the lab.
class PendulumModel {
  PendulumModel({this.length = 1.5, this.gravity = 9.81, double startDeg = 40}) : startRad = startDeg * math.pi / 180 {
    reset();
  }
  double length, gravity;
  final double startRad;
  late double angle, velocity;
  double time = 0;

  void reset() {
    angle = startRad;
    velocity = 0;
    time = 0;
  }

  /// The period for a small swing: 2π√(L/g).
  double get smallAnglePeriod => 2 * math.pi * math.sqrt(length / gravity);

  /// Moves forward by [dt] seconds in small steps.
  void step(double dt) {
    var left = dt;
    while (left > 0) {
      final h = math.min(left, 1 / 240);
      velocity += -(gravity / length) * math.sin(angle) * h;
      angle += velocity * h;
      time += h;
      left -= h;
    }
  }

  /// Fractions of the starting energy that are movement and height, always adding up to 1.
  double get potentialFraction {
    final top = 1 - math.cos(startRad);
    if (top <= 0) return 0;
    return ((1 - math.cos(angle)) / top).clamp(0.0, 1.0);
  }

  double get kineticFraction => 1 - potentialFraction;
}

/// A ball thrown from the ground, with no air: where it lands, how high it goes, and how long it takes.
class ProjectileModel {
  const ProjectileModel({required this.speed, required this.angleDeg, required this.gravity});
  final double speed, angleDeg, gravity;
  double get _a => angleDeg * math.pi / 180;
  double get flightTime => 2 * speed * math.sin(_a) / gravity;
  double get range => speed * speed * math.sin(2 * _a) / gravity;
  double get maxHeight => math.pow(speed * math.sin(_a), 2) / (2 * gravity);

  /// Position (x, height) after [t] seconds, held at the ground once it has landed.
  (double, double) at(double t) {
    final c = t.clamp(0.0, flightTime);
    return (speed * math.cos(_a) * c, math.max(0, speed * math.sin(_a) * c - gravity * c * c / 2));
  }
}

// ------------------------------------------------------------------ Ohm's law

/// V = I x R, and the power P = V x I that a bulb turns into light and heat.
class OhmModel {
  const OhmModel({this.volts = 9, this.ohms = 30});
  final double volts, ohms;
  double get amps => ohms <= 0 ? 0 : volts / ohms;
  double get watts => volts * amps;
  /// 0..1: how bright a small bulb would be (full at 5 W).
  double get brightness => (watts / 5).clamp(0.0, 1.0);
}

// ------------------------------------------------------------------ forces and motion

/// F = m x a with friction: the push has to beat the friction before the block speeds up.
class ForceModel {
  const ForceModel({this.mass = 5, this.push = 30, this.friction = .2});
  final double mass, push, friction;
  double get frictionForce => friction * mass * 9.81;
  double get net => push - frictionForce;
  double get acceleration => net / mass;

  /// Moves a block that has speed [v] forward by [dt]; returns the new speed (never negative: friction stops it, it does not push it back).
  double nextSpeed(double v, double dt) {
    final a = acceleration;
    if (a >= 0) return v + a * dt;
    return math.max(0, v + a * dt);
  }
}

// ------------------------------------------------------------------ unit circle

class AngleModel {
  const AngleModel(this.degrees);
  final double degrees;
  double get rad => degrees * math.pi / 180;
  double get sine => math.sin(rad);
  double get cosine => math.cos(rad);
  /// null where the tangent does not exist (90 and 270 degrees).
  double? get tangent => cosine.abs() < 1e-9 ? null : sine / cosine;
}

// ------------------------------------------------------------------ two dice

/// Rolls two dice again and again; the more rolls, the closer the tally gets to the true chances.
class DiceModel {
  DiceModel([math.Random? r]) : _r = r ?? math.Random();
  final math.Random _r;
  final List<int> tally = List.filled(13, 0);
  int a = 1, b = 1, rolls = 0;

  void roll([int times = 1]) {
    for (var i = 0; i < times; i++) {
      a = _r.nextInt(6) + 1;
      b = _r.nextInt(6) + 1;
      tally[a + b]++;
      rolls++;
    }
  }

  void clear() {
    tally.fillRange(0, 13, 0);
    rolls = 0;
    a = b = 1;
  }

  /// The true chance of a sum of two dice: 1/36, 2/36, ... 6/36 for seven.
  static double chanceOf(int sum) => sum < 2 || sum > 12 ? 0 : (6 - (sum - 7).abs()) / 36;
  double seen(int sum) => rolls == 0 ? 0 : tally[sum] / rolls;
}

// ------------------------------------------------------------------ pH

class PhModel {
  const PhModel(this.ph);
  final double ph;
  double get hydrogen => math.pow(10, -ph).toDouble();
  /// 'acid', 'neutral' or 'base'.
  String get kind => ph < 6.5 ? 'acid' : ph > 7.5 ? 'base' : 'neutral';
  /// Litmus: red in acid, blue in base.
  String get litmus => ph < 7 ? 'red' : 'blue';
  /// The universal indicator colour as 0xRRGGBB, from red (strong acid) through green (neutral) to violet (strong base).
  int get indicator {
    const stops = [0xE53935, 0xF4511E, 0xFB8C00, 0xFDD835, 0xC0CA33, 0x43A047, 0x26A69A, 0x1E88E5, 0x3949AB, 0x5E35B1, 0x6A1B9A];
    final x = (ph / 14 * (stops.length - 1)).clamp(0.0, stops.length - 1.0);
    final i = x.floor(), j = math.min(i + 1, stops.length - 1), t = x - i;
    int ch(int c, int s) => (c >> s) & 0xFF;
    int mix(int s) => (ch(stops[i], s) + (ch(stops[j], s) - ch(stops[i], s)) * t).round();
    return (mix(16) << 16) | (mix(8) << 8) | mix(0);
  }
}

// ------------------------------------------------------------------ graph transformer

enum BaseCurve { square, absolute, sine, cube }

/// y = a x f(b x (x - h)) + k: stretch, squash, flip and slide a basic curve.
class CurveModel {
  const CurveModel({this.base = BaseCurve.square, this.a = 1, this.b = 1, this.h = 0, this.k = 0});
  final BaseCurve base;
  final double a, b, h, k;
  static double f(BaseCurve c, double x) => switch (c) {
        BaseCurve.square => x * x,
        BaseCurve.absolute => x.abs(),
        BaseCurve.sine => math.sin(x),
        BaseCurve.cube => x * x * x,
      };
  double y(double x) => a * f(base, b * (x - h)) + k;
}

// ------------------------------------------------------------------ predators and prey

/// The Lotka-Volterra model: prey grow, predators eat prey, predators need prey to live. The two numbers rise and fall in turn.
class PredatorPreyModel {
  PredatorPreyModel({this.birth = 1.0, this.eating = .02}) {
    reset();
  }
  double birth, eating;
  static const death = .6, gain = .01;
  double prey = 60, predators = 25;
  final List<(double, double)> history = [];

  void reset() {
    prey = 60;
    predators = 25;
    history
      ..clear()
      ..add((prey, predators));
  }

  void step(double dt) {
    const sub = 20;
    final h = dt / sub;
    for (var i = 0; i < sub; i++) {
      final dPrey = birth * prey - eating * prey * predators;
      final dPred = gain * prey * predators - death * predators;
      prey = math.max(0.01, prey + dPrey * h);
      predators = math.max(0.01, predators + dPred * h);
    }
    history.add((prey, predators));
    if (history.length > 400) history.removeAt(0);
  }
}

// ------------------------------------------------------------------ titration

/// 25 mL of 0.10 M strong acid, with 0.10 M strong base added from a burette. The pH jumps at 25 mL.
class TitrationModel {
  const TitrationModel([this.baseMl = 0]);
  final double baseMl;
  static const acidMl = 25.0, molarity = .10;
  double get ph {
    final molH = acidMl * molarity / 1000, molOH = baseMl * molarity / 1000, total = (acidMl + baseMl) / 1000;
    final excess = molH - molOH;
    if (excess.abs() < 1e-9) return 7;
    return excess > 0 ? -math.log(excess / total) / math.ln10 : 14 + math.log(-excess / total) / math.ln10;
  }

  bool get pink => ph > 8.2; // phenolphthalein
  bool get atEndpoint => (baseMl - acidMl).abs() < .3;
}

// ------------------------------------------------------------------ balancing equations

class Species {
  const Species(this.formula, this.atoms, {required this.left});
  final String formula;
  final Map<String, int> atoms;
  final bool left;
}

class EquationPuzzle {
  EquationPuzzle(this.species) : coeff = List.filled(species.length, 1);
  final List<Species> species;
  final List<int> coeff;

  Map<String, int> count(bool left) {
    final out = <String, int>{};
    for (var i = 0; i < species.length; i++) {
      if (species[i].left != left) continue;
      species[i].atoms.forEach((el, n) => out[el] = (out[el] ?? 0) + n * coeff[i]);
    }
    return out;
  }

  bool get balanced {
    final l = count(true), r = count(false);
    if (l.length != r.length) return false;
    for (final e in l.entries) {
      if (r[e.key] != e.value) return false;
    }
    return true;
  }

  void bump(int i, int by) => coeff[i] = (coeff[i] + by).clamp(1, 9);

  static List<EquationPuzzle> all() => [
        EquationPuzzle(const [Species('H\u2082', {'H': 2}, left: true), Species('O\u2082', {'O': 2}, left: true), Species('H\u2082O', {'H': 2, 'O': 1}, left: false)]),
        EquationPuzzle(const [Species('N\u2082', {'N': 2}, left: true), Species('H\u2082', {'H': 2}, left: true), Species('NH\u2083', {'N': 1, 'H': 3}, left: false)]),
        EquationPuzzle(const [Species('CH\u2084', {'C': 1, 'H': 4}, left: true), Species('O\u2082', {'O': 2}, left: true), Species('CO\u2082', {'C': 1, 'O': 2}, left: false), Species('H\u2082O', {'H': 2, 'O': 1}, left: false)]),
        EquationPuzzle(const [Species('Fe', {'Fe': 1}, left: true), Species('O\u2082', {'O': 2}, left: true), Species('Fe\u2082O\u2083', {'Fe': 2, 'O': 3}, left: false)]),
        EquationPuzzle(const [Species('C\u2083H\u2088', {'C': 3, 'H': 8}, left: true), Species('O\u2082', {'O': 2}, left: true), Species('CO\u2082', {'C': 1, 'O': 2}, left: false), Species('H\u2082O', {'H': 2, 'O': 1}, left: false)]),
      ];
}
