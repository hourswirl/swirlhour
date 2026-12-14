import 'model.dart';
import 'rng.dart';
import 'rules.dart';

/// Times are rounded to 3 decimals when a mark or bell is added (halves
/// away from zero, as the prototype's `r3`).
double _r3(double x) => (x * 1000).round() / 1000;

/// Answer-first cake composer (prototype `compose()`): same RNG draw order,
/// bell rests, rounding and merging.
CakeSpec compose(int seed, Dials d) {
  final rng = Mulberry32(seed);
  var t = Rules.leadIn;
  final end = Rules.leadIn + d.length;
  final bellPlan = <double>[
    for (var i = 0; i < d.swaps; i++) Rules.leadIn + d.length * (i + 1) / (d.swaps + 1),
  ];
  final bells = <double>[];
  final segs = <Mark>[];
  while (true) {
    if (bellPlan.isNotEmpty && t >= bellPlan.first) {
      bellPlan.removeAt(0);
      bells.add(_r3(t + Rules.bellRest / 2));
      t += Rules.bellRest;
      continue;
    }
    final speedMul = 1.0 + d.ramp * (t - Rules.leadIn) / d.length;
    MarkKind kind;
    double dur;
    Frosting colour;
    if (rng.chance(d.dot)) {
      kind = MarkKind.dot;
      dur = Rules.dotLength;
      colour = rng.chance(0.5) ? Frosting.pink : Frosting.mint;
    } else {
      kind = MarkKind.band;
      dur = rng.range(d.bandMin, d.bandMax) / speedMul;
      final r = rng.next();
      colour = r < d.cream
          ? Frosting.cream
          : (r < d.cream + (1 - d.cream) / 2 ? Frosting.pink : Frosting.mint);
    }
    if (t + dur > end) break;
    // The golden draw happens for dots too.
    final golden = rng.chance(d.golden) && kind == MarkKind.band;
    segs.add(Mark(_r3(t), _r3(t + dur), colour, kind, golden));
    t += dur; // t itself stays unrounded
    if (d.joined > 0 && kind == MarkKind.band && colour != Frosting.cream && rng.chance(d.joined)) {
      continue; // gapless switch
    }
    t += rng.range(d.gapMin, d.gapMax) / speedMul;
  }
  // A band followed with no gap by the same frosting merges into one band.
  final merged = <Mark>[];
  for (final s in segs) {
    if (merged.isNotEmpty && (merged.last.t1 - s.t0).abs() < 1e-6 && merged.last.frosting == s.frosting) {
      final m = merged.removeLast();
      merged.add(Mark(m.t0, s.t1, s.frosting, MarkKind.band, m.golden || s.golden));
    } else {
      merged.add(s);
    }
  }
  return CakeSpec(marks: List.unmodifiable(merged), bells: List.unmodifiable(bells), length: d.length, ramp: d.ramp);
}
