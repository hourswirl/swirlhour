/// Core data types shared by the engine, the screens and the store.
/// Final public API (phase 1). See docs/GDD.md §2–§5.
library;

/// Frosting codes match the prototype: none 0, pink 1, mint 2, cream 3.
enum Frosting { none, pink, mint, cream }

enum MarkKind { band, dot }

/// One mark on the cake: pipe [frosting] from [t0] to [t1] seconds.
class Mark {
  const Mark(this.t0, this.t1, this.frosting, this.kind, this.golden);
  final double t0;
  final double t1;
  final Frosting frosting;
  final MarkKind kind;
  final bool golden;

  double get length => t1 - t0;

  @override
  String toString() => 'Mark($t0, $t1, ${frosting.name}, ${kind.name}, $golden)';
}

/// Composer dials (docs/prototype/pipe_sim.py `BOOKS`).
class Dials {
  const Dials({
    required this.length,
    required this.bandMin,
    required this.bandMax,
    required this.gapMin,
    required this.gapMax,
    required this.dot,
    required this.cream,
    required this.golden,
    required this.joined,
    required this.swaps,
    required this.ramp,
  });
  final double length;
  final double bandMin;
  final double bandMax;
  final double gapMin;
  final double gapMax;
  final double dot;
  final double cream;
  final double golden;
  final double joined;
  final int swaps;
  final double ramp;

  Dials copyWith({double? length, double? bandMin, double? bandMax, double? gapMin, double? gapMax}) => Dials(
        length: length ?? this.length,
        bandMin: bandMin ?? this.bandMin,
        bandMax: bandMax ?? this.bandMax,
        gapMin: gapMin ?? this.gapMin,
        gapMax: gapMax ?? this.gapMax,
        dot: dot,
        cream: cream,
        golden: golden,
        joined: joined,
        swaps: swaps,
        ramp: ramp,
      );
}

/// A composed cake: its marks, bag-swap bell times and the dials that
/// shape its visual speed.
class CakeSpec {
  const CakeSpec({required this.marks, required this.bells, required this.length, required this.ramp});
  final List<Mark> marks;
  final List<double> bells;
  final double length;
  final double ramp;

  /// The run finishes 0.6 s after the last mark ends.
  double get endTime => (marks.isEmpty ? 0 : marks.last.t1) + 0.6;
}

enum Grade { neat, fine, blob, smudge }

/// Emitted by [PipingRun.advance] whenever a mark or gap is graded.
class GradeEvent {
  const GradeEvent({
    required this.grade,
    required this.time,
    required this.markIndex,
    required this.golden,
    required this.points,
  });
  final Grade grade;

  /// Cake time at which the grade was decided.
  final double time;

  /// Index of the mark, or -1 for a gap (smudge).
  final int markIndex;

  /// A golden-cherry mark piped Neat.
  final bool golden;

  /// Points added by this grade (after multipliers; may be negative for smudges).
  final int points;
}

/// One stretch of piped frosting in the recording.
class PipedRun {
  const PipedRun(this.t0, this.t1, this.frosting);
  final double t0;
  final double t1;
  final Frosting frosting;

  List<num> toJson() => [t0, t1, frosting.index];
  static PipedRun fromJson(List<dynamic> j) =>
      PipedRun((j[0] as num).toDouble(), (j[1] as num).toDouble(), Frosting.values[(j[2] as num).toInt()]);
}

enum RunEnd { served, refused, slumped, abandoned }

enum PlayMode { order, special, rush }

/// Final outcome of one cake.
class RunResult {
  const RunResult({
    required this.end,
    required this.stars,
    required this.accuracy,
    required this.points,
    required this.neat,
    required this.fine,
    required this.blobs,
    required this.smudges,
    required this.longestFlow,
    required this.sugarRushes,
    required this.goldenNeat,
    required this.piped,
    required this.duration,
    required this.endTime,
    this.dotBlobs = 0,
    this.bellSlips = 0,
  });
  final RunEnd end;
  final int stars;
  final double accuracy;
  final int points;
  final int neat;
  final int fine;
  final int blobs;
  final int smudges;
  final int longestFlow;
  final int sugarRushes;
  final int goldenNeat;
  final List<PipedRun> piped;

  /// Seconds of cake time actually played.
  final double duration;

  /// The cake's full end time (for drawing the recording).
  final double endTime;

  /// Blobs on dot marks (Cake Slumped hint, GDD §6.8).
  final int dotBlobs;

  /// Slips within 1.2 s after a bag-swap bell (Cake Slumped hint): a Blob
  /// whose mark starts 0..1.2 s after a bell, or a Smudge whose gap core
  /// ends 0..1.2 s after a bell.
  final int bellSlips;

  bool get served => end == RunEnd.served;
  bool get flawless => served && blobs == 0 && smudges == 0 && fine == 0;
}

/// Summary of a finished Lunch Rush run.
class RushSummary {
  const RushSummary({
    required this.served,
    required this.points,
    required this.longestFlow,
    required this.sugarRushes,
    required this.goldenNeat,
    required this.milestones,
    required this.seconds,
    this.neat = 0,
  });
  final int served;
  final int points;
  final int longestFlow;
  final int sugarRushes;
  final int goldenNeat;

  /// Milestones (5, 10, 15, 20, 30, 40, 50) reached in this run.
  final List<int> milestones;

  /// Total seconds the run lasted.
  final double seconds;

  /// Neat marks piped in the cakes that counted (Baker's Notebook).
  final int neat;
}
