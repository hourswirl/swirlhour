import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/engine/grading.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/engine/run.dart';

import 'fixtures_data.dart';
import 'fixtures_file_web.dart' if (dart.library.io) 'fixtures_file_io.dart' as src;

/// The fixture file's text on the VM, null in the browser.
String? fixturesFileText() => src.readFixturesFile();

Map<String, dynamic>? _cache;

/// docs/prototype/fixtures.json (read from the file on the VM, from the
/// embedded copy in the browser).
Map<String, dynamic> fixtures() =>
    _cache ??= jsonDecode(fixturesFileText() ?? fixturesJson) as Map<String, dynamic>;

double d(Object? v) => (v as num).toDouble();

void expectDials(Dials x, Map<String, dynamic> j, String where) {
  void near(double a, Object? b, String k) => expect(a, closeTo(d(b), 1e-12), reason: '$where dial $k');
  near(x.length, j['length'], 'length');
  near(x.bandMin, j['band_min'], 'band_min');
  near(x.bandMax, j['band_max'], 'band_max');
  near(x.gapMin, j['gap_min'], 'gap_min');
  near(x.gapMax, j['gap_max'], 'gap_max');
  near(x.dot, j['dot'], 'dot');
  near(x.cream, j['cream'], 'cream');
  near(x.golden, j['golden'], 'golden');
  near(x.joined, j['joined'], 'joined');
  expect(x.swaps, j['swaps'], reason: '$where dial swaps');
  near(x.ramp, j['ramp'], 'ramp');
}

void expectCake(CakeSpec c, Map<String, dynamic> j, String where) {
  final marks = j['marks'] as List;
  expect(c.marks.length, marks.length, reason: '$where mark count');
  for (var i = 0; i < marks.length; i++) {
    final m = marks[i] as List;
    final x = c.marks[i];
    expect(x.t0, closeTo(d(m[0]), 1e-9), reason: '$where mark $i t0');
    expect(x.t1, closeTo(d(m[1]), 1e-9), reason: '$where mark $i t1');
    expect(x.frosting.index, m[2], reason: '$where mark $i frosting');
    expect(x.kind.name, m[3], reason: '$where mark $i kind');
    expect(x.golden, m[4], reason: '$where mark $i golden');
  }
  final bells = j['bells'] as List;
  expect(c.bells.length, bells.length, reason: '$where bell count');
  for (var i = 0; i < bells.length; i++) {
    expect(c.bells[i], closeTo(d(bells[i]), 1e-9), reason: '$where bell $i');
  }
  expect(c.endTime, closeTo(d(j['endTime']), 1e-9), reason: '$where endTime');
}

/// The prototype's `bot_pipe` with no timing error: a perfect player's
/// 120 Hz history (dots held 0.12 s from their start).
List<int> perfectHistory(CakeSpec cake) {
  final len = ((cake.marks.last.t1 + 1.0) / sampleDt).toInt();
  final h = List<int>.filled(len, 0);
  for (final s in cake.marks) {
    final t0 = s.t0;
    final t1 = s.kind == MarkKind.dot ? t0 + 0.12 : s.t1;
    final a = (t0 / sampleDt).toInt();
    final b = (t1 / sampleDt).toInt();
    for (var k = a < 0 ? 0 : a; k < b && k < len; k++) {
      h[k] = s.frosting.index;
    }
  }
  return h;
}

/// Run-length recording of a history (prototype `runs_of`).
List<PipedRun> runsOf(List<int> h) {
  final out = <PipedRun>[];
  var k = 0;
  while (k < h.length) {
    if (h[k] == 0) {
      k++;
      continue;
    }
    var j = k;
    while (j < h.length && h[j] == h[k]) {
      j++;
    }
    out.add(PipedRun(k * sampleDt, j * sampleDt, Frosting.values[h[k]]));
    k = j;
  }
  return out;
}

/// Holds the pads that pipe [f] at the run's current time.
void padsFor(PipingRun run, Frosting f) {
  final swapped = run.swappedAt(run.time);
  switch (f) {
    case Frosting.none:
      run.setPads(left: false, right: false);
    case Frosting.cream:
      run.setPads(left: true, right: true);
    case Frosting.pink:
      run.setPads(left: !swapped, right: swapped);
    case Frosting.mint:
      run.setPads(left: swapped, right: !swapped);
  }
}

/// Drives [run] at 1/120 s steps with the pads set from history [h] at each
/// step, until it finishes. Returns every event.
List<GradeEvent> driveHistory(PipingRun run, List<int> h, {bool untilDecided = false}) {
  final events = <GradeEvent>[];
  var k = 0;
  while (!run.finished && !(untilDecided && run.decided)) {
    padsFor(run, Frosting.values[k < h.length ? h[k] : 0]);
    events.addAll(run.advance(sampleDt));
    k++;
  }
  return events;
}
