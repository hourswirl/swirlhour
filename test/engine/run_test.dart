import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/engine/grading.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/engine/rules.dart';
import 'package:swirl_hour/engine/run.dart';
import 'package:swirl_hour/engine/scorer.dart';

import 'helpers.dart';

/// Checks [events] against fixture events [[time, mark, grade, gain, total]].
void expectEvents(List<GradeEvent> events, List fx, String where) {
  expect(events.length, fx.length, reason: '$where event count');
  var total = 0;
  for (var i = 0; i < fx.length; i++) {
    final e = fx[i] as List;
    final x = events[i];
    total = total + x.points < 0 ? 0 : total + x.points;
    expect(x.time, closeTo(d(e[0]), 1e-9), reason: '$where event $i time');
    expect(x.markIndex, e[1], reason: '$where event $i mark');
    expect(x.grade.name, e[2], reason: '$where event $i grade');
    expect(x.points, e[3], reason: '$where event $i gain');
    expect(total, e[4], reason: '$where event $i total');
  }
}

void expectResult(RunResult r, Map<String, dynamic> j, String where) {
  expect(r.accuracy, closeTo(d(j['acc']), 1e-12), reason: '$where acc');
  expect(r.stars, j['stars'], reason: '$where stars');
  expect(r.points, j['points'], reason: '$where points');
  expect(r.neat, j['neat'], reason: '$where neat');
  expect(r.fine, j['fine'], reason: '$where fine');
  expect(r.blobs, j['blob'], reason: '$where blob');
  expect(r.smudges, j['smudge'], reason: '$where smudge');
  expect(r.goldenNeat, j['golden_neat'], reason: '$where golden_neat');
  expect(r.sugarRushes, j['rushes'], reason: '$where rushes');
  expect(r.longestFlow, j['longest'], reason: '$where longest');
  expect(r.end == RunEnd.slumped, j['slump_time'] != null, reason: '$where slump');
}

/// A hand-made cake: [n] bands of 1 s with 0.5 s gaps, alternating colours.
CakeSpec bandCake(int n, {List<int> golden = const [], List<double> bells = const []}) {
  final marks = <Mark>[];
  var t = Rules.leadIn;
  for (var i = 0; i < n; i++) {
    marks.add(Mark(t, t + 1.0, i.isEven ? Frosting.pink : Frosting.mint, MarkKind.band, golden.contains(i)));
    t += 1.5;
  }
  return CakeSpec(marks: marks, bells: bells, length: t - Rules.leadIn, ramp: 0);
}

void main() {
  final f = fixtures();

  group('scored plays', () {
    for (final p in f['plays'] as List) {
      final play = p as Map<String, dynamic>;
      final order = play['order'] as int;
      final piped = [for (final r in play['piped'] as List) PipedRun.fromJson(r as List)];
      final cake = cakeForOrder(order);

      test('order $order: scoreRecording', () {
        expectEvents(playRecording(cake, piped).events, play['events'] as List, 'offline $order');
        expectResult(scoreRecording(cake, piped), play['result'] as Map<String, dynamic>, 'offline $order');
      });

      test('order $order: PipingRun live', () {
        final run = PipingRun(cake);
        final events = driveHistory(run, historyOf(piped));
        expectEvents(events, play['events'] as List, 'live $order');
        expect(run.events.length, events.length);
        expect(run.finished, isTrue);
        expect(run.decided, isTrue);
        final r = run.result();
        expectResult(r, play['result'] as Map<String, dynamic>, 'live $order');
        expect(r.served, isTrue);
        // The live recording is the fixture recording.
        expect(r.piped.length, piped.length);
        for (var i = 0; i < piped.length; i++) {
          expect(r.piped[i].t0, closeTo(piped[i].t0, 1e-9));
          expect(r.piped[i].t1, closeTo(piped[i].t1, 1e-9));
          expect(r.piped[i].frosting, piped[i].frosting);
        }
        expect(r.endTime, cake.endTime);
      });
    }
  });

  test('stars and slump limit', () {
    expect(starsFor(1.0), 3);
    expect(starsFor(0.94), 3);
    expect(starsFor(0.9399), 2);
    expect(starsFor(0.80), 2);
    expect(starsFor(0.7999), 1);
    expect(starsFor(0.62), 1);
    expect(starsFor(0.6199), 0);
    expect(starsFor(0.0), 0);
    expect(slumpLimit(0), 4);
    expect(slumpLimit(18), 4); // ceil(3.96)
    expect(slumpLimit(19), 5); // ceil(4.18)
    expect(slumpLimit(30), 7); // ceil(6.6)
    expect(slumpLimit(50), 11);
  });

  group('a perfect pipe gives 3 swirls and never slumps', () {
    void check(CakeSpec cake, String where) {
      final h = perfectHistory(cake);
      final off = scoreRecording(cake, runsOf(h));
      final run = PipingRun(cake);
      final events = driveHistory(run, h);
      final live = run.result();
      for (final r in [off, live]) {
        expect(r.stars, 3, reason: where);
        expect(r.end, RunEnd.served, reason: where);
        expect(r.blobs + r.smudges, 0, reason: where);
        expect(r.flawless, r.fine == 0, reason: where);
      }
      expect(live.points, off.points, reason: where);
      expect(events.length, playRecording(cake, runsOf(h)).events.length, reason: where);
    }

    test('all 46 orders', () {
      for (var n = 1; n <= orderCount; n++) {
        check(cakeForOrder(n), 'order $n');
      }
    });
    test('7 sample days', () {
      for (var i = 0; i < 7; i++) {
        final day = DateTime(2026, 12, 4 + i * 5);
        check(cakeForDate(day), 'day $day');
      }
    });
    test('Lunch Rush cakes k = 0..60', () {
      for (var k = 0; k <= 60; k++) {
        check(cakeForRush(777, k), 'rush $k');
      }
    });
  });

  test('live grades with uneven frames equal the offline score of the recording', () {
    final cake = cakeForOrder(40);
    final h = perfectHistory(cake);
    final run = PipingRun(cake);
    const frames = [1 / 30, 1 / 60, 0.013, 1 / 45, 0.0049];
    final events = <GradeEvent>[];
    var i = 0;
    while (!run.finished) {
      final k = (run.time / sampleDt).floor();
      padsFor(run, Frosting.values[k < h.length ? h[k] : 0]);
      events.addAll(run.advance(frames[i++ % frames.length]));
    }
    final off = playRecording(cake, run.piped).events;
    expect(events.length, off.length);
    for (var j = 0; j < off.length; j++) {
      expect(events[j].time, off[j].time);
      expect(events[j].grade, off[j].grade);
      expect(events[j].points, off[j].points);
    }
    expect(run.result().points, scoreRecording(cake, run.piped).points);
    expect(run.time, greaterThanOrEqualTo(cake.endTime - 1e-9));
  });

  test('slump at the limit ends the run at once', () {
    final cake = bandCake(10); // limit 4
    final run = PipingRun(cake);
    expect(run.slumpAt, 4);
    final events = driveHistory(run, const []);
    expect(events.length, 4);
    expect(events.every((e) => e.grade == Grade.blob), isTrue);
    expect(run.slumped, isTrue);
    expect(run.finished, isTrue);
    expect(run.decided, isTrue);
    expect(run.slips, 4);
    expect(run.advance(1 / 30), isEmpty);
    final r = run.result();
    expect(r.end, RunEnd.slumped);
    expect(r.stars, 0);
    expect(r.duration, closeTo(cake.marks[3].t1 + Rules.grace, 1e-12));
    // Three slips do not slump.
    final h = perfectHistory(cake);
    for (final i in [0, 1, 2]) {
      final m = cake.marks[i];
      for (var k = (m.t0 / sampleDt).floor(); k < (m.t1 / sampleDt).floor(); k++) {
        h[k] = 0;
      }
    }
    final r3 = scoreRecording(cake, runsOf(h));
    expect(r3.blobs, 3);
    expect(r3.end, RunEnd.served); // 7/10 = 0.7 -> 1 swirl
    expect(r3.stars, 1);
  });

  test('Sugar Rush after 8 Neats: 6 s long, the 8th Neat not doubled', () {
    final cake = bandCake(16);
    final run = PipingRun(cake);
    final events = driveHistory(run, perfectHistory(cake));
    expect(events.length, 16);
    expect(events.every((e) => e.grade == Grade.neat), isTrue);
    // flowBefore = i: 100 * (20 + i) ~/ 20, doubled while active.
    final start = events[7].time;
    for (var i = 0; i < 16; i++) {
      final base = 100 * (20 + i) ~/ 20;
      final active = i > 7 && events[i].time < start + Rules.sugarRushSeconds;
      expect(events[i].points, base * (active ? 2 : 1), reason: 'neat ${i + 1}');
    }
    expect(events[7].points, 135);
    expect(events[8].points, 280); // 100 * 28 ~/ 20 * 2
    // Marks every 1.5 s: Neats 9..11 are inside the 6 s, Neat 12 is at +6 s.
    expect(events[10].time - start, lessThan(6.0));
    expect(events[11].time - start, closeTo(6.0, 1e-9));
    expect(events[12].points, 100 * 32 ~/ 20);
    expect(run.sugarRushes, 1);
    // The streak counts only Neats outside the Sugar Rush.
    final after = [for (var i = 8; i < 16; i++) if (events[i].time >= start + Rules.sugarRushSeconds) i];
    expect(run.streak, after.length);
    expect(run.result().sugarRushes, 1);
  });

  test('a Fine resets the streak but keeps flow; Smudge is a flat -25', () {
    final cake = bandCake(4);
    final h = perfectHistory(cake);
    // Mark 1 (index 1) only 70% covered -> Fine.
    final m = cake.marks[1];
    for (var k = (m.t0 / sampleDt).floor(); k < ((m.t0 + 0.3) / sampleDt).floor(); k++) {
      h[k] = 0;
    }
    // Pipe in the gap between marks 2 and 3 -> Smudge.
    final g0 = cake.marks[2].t1, g1 = cake.marks[3].t0;
    for (var k = ((g0 + 0.1) / sampleDt).floor(); k < ((g1 - 0.1) / sampleDt).floor(); k++) {
      h[k] = 1;
    }
    final ev = playRecording(cake, runsOf(h)).events;
    expect(ev.map((e) => e.grade).toList(), [Grade.neat, Grade.fine, Grade.neat, Grade.smudge, Grade.neat]);
    expect(ev.map((e) => e.points).toList(), [100, 52, 105, -25, 100]);
    expect(ev[3].markIndex, -1);
  });

  test('golden bonus, dot blobs and bell slips are counted', () {
    final cake = CakeSpec(
      marks: const [
        Mark(1.6, 2.6, Frosting.pink, MarkKind.band, true),
        Mark(3.0, 3.16, Frosting.mint, MarkKind.dot, false),
        Mark(4.6, 5.6, Frosting.mint, MarkKind.band, false),
      ],
      bells: const [4.0],
      length: 4,
      ramp: 0,
    );
    final run = PipingRun(cake);
    final h = perfectHistory(cake);
    for (var k = (3.0 / sampleDt).floor(); k < (3.2 / sampleDt).floor(); k++) {
      h[k] = 0; // miss the dot
    }
    for (var k = (4.6 / sampleDt).floor(); k < (5.6 / sampleDt).floor(); k++) {
      h[k] = 1; // wrong bag right after the bell
    }
    final ev = driveHistory(run, h);
    expect(ev[0].golden, isTrue);
    expect(ev[0].points, 250);
    final r = run.result();
    expect(r.goldenNeat, 1);
    expect(r.blobs, 2);
    expect(r.dotBlobs, 1);
    expect(r.bellSlips, 1);
  });

  test('bags swap at each bell; cream is both thumbs', () {
    final cake = CakeSpec(marks: const [Mark(1.6, 9.0, Frosting.pink, MarkKind.band, false)],
        bells: const [3.0, 5.0], length: 8, ramp: 0);
    final run = PipingRun(cake);
    expect(run.swappedAt(2.99), isFalse);
    expect(run.swappedAt(3.0), isTrue);
    expect(run.swappedAt(5.0), isFalse);
    run.setPads(left: true, right: false);
    expect(run.currentFrosting, Frosting.pink);
    run.setPads(left: true, right: true);
    expect(run.currentFrosting, Frosting.cream);
    run.setPads(left: false, right: false);
    expect(run.currentFrosting, Frosting.none);
    while (run.time < 3.2) {
      run.advance(1 / 60);
    }
    expect(run.leftColour, Frosting.mint);
    expect(run.rightColour, Frosting.pink);
    run.setPads(left: false, right: true);
    expect(run.currentFrosting, Frosting.pink);
  });

  test('Lunch Rush carry: Sugar Rush waits through the lead-in', () {
    final cake = bandCake(5);
    final run = PipingRun(cake, initialFlow: 5, initialStreak: 3, initialSugarRush: 2.0);
    expect(run.longestFlow, 5);
    run.advance(1 / 60);
    expect(run.sugarRush, isFalse); // lead-in
    expect(run.sugarRushLeft, 2.0);
    final events = driveHistory(run, perfectHistory(cake));
    // Mark 0 graded at 2.69 is inside [1.6, 3.6): doubled; mark 1 at 4.19 is not.
    expect(events[0].points, 100 * 25 ~/ 20 * 2);
    expect(events[1].points, 100 * 26 ~/ 20);
    expect(run.streak, 3 + 4); // the first Neat was inside the Sugar Rush
    expect(run.sugarRushCarry, 0);
  });
}
