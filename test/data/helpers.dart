import 'package:swirl_hour/engine/model.dart';

/// A cake result for store tests.
RunResult cake({
  int stars = 2,
  int points = 1000,
  int golden = 0,
  RunEnd? end,
  int neat = 10,
  int fine = 2,
  int blobs = 0,
  int smudges = 0,
  int longestFlow = 5,
  int sugarRushes = 0,
  double duration = 30,
  List<PipedRun> piped = const [PipedRun(1.6, 2.4, Frosting.pink)],
}) =>
    RunResult(
      end: end ?? (stars >= 1 ? RunEnd.served : RunEnd.refused),
      stars: stars,
      accuracy: 0.85,
      points: points,
      neat: neat,
      fine: fine,
      blobs: blobs,
      smudges: smudges,
      longestFlow: longestFlow,
      sugarRushes: sugarRushes,
      goldenNeat: golden,
      piped: piped,
      duration: duration,
      endTime: 31.2,
    );

RushSummary rushRun({
  int served = 6,
  int points = 3000,
  int golden = 0,
  int longestFlow = 10,
  int sugarRushes = 0,
  double seconds = 90,
  int neat = 0,
}) =>
    RushSummary(
      served: served,
      points: points,
      longestFlow: longestFlow,
      sugarRushes: sugarRushes,
      goldenNeat: golden,
      milestones: [for (final m in const [5, 10, 15, 20, 30, 40, 50]) if (m <= served) m],
      seconds: seconds,
      neat: neat,
    );

final now = DateTime(2026, 12, 4, 15, 30);
DateTime day(int d, {int month = 12}) => DateTime(2026, month, d, 10);
