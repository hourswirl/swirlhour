import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../data/pantry_catalog.dart';
import '../data/store_scope.dart';
import '../engine/model.dart';
import '../engine/run.dart';
import '../game/run_controller.dart' show bagSwapAt;
import '../game/strip_source.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/buttons.dart';
import '../widgets/plate.dart';
import '../widgets/thumb_pads.dart';
import 'piping/cake_strip.dart';

/// One lesson plate: its title, its Fig. line and a 6 s practice cake.
class Lesson {
  const Lesson(this.title, this.line, this.cake);
  final String title;
  final String line;
  final CakeSpec cake;
}

/// The four Piping Lessons (GDD §6.14). Each practice cake is 6 s long
/// (last mark ends at 5.4 s) and loops.
const lessons = <Lesson>[
  Lesson(
    'Pink and mint',
    'Fig. A · Left thumb pink, right thumb mint. Lift between marks.',
    CakeSpec(
      marks: [
        Mark(1.6, 2.4, Frosting.pink, MarkKind.band, false),
        Mark(2.9, 3.7, Frosting.mint, MarkKind.band, false),
        Mark(4.2, 4.7, Frosting.pink, MarkKind.band, false),
        Mark(5.0, 5.4, Frosting.mint, MarkKind.band, false),
      ],
      bells: [],
      length: 6,
      ramp: 0,
    ),
  ),
  Lesson(
    'Cream',
    'Fig. B · Both thumbs together pipe cream.',
    CakeSpec(
      marks: [
        Mark(1.6, 2.5, Frosting.cream, MarkKind.band, false),
        Mark(3.0, 3.6, Frosting.pink, MarkKind.band, false),
        Mark(4.1, 5.4, Frosting.cream, MarkKind.band, false),
      ],
      bells: [],
      length: 6,
      ramp: 0,
    ),
  ),
  Lesson(
    'Dots',
    'Fig. C · Dots are quick taps. Hold too long and you smudge.',
    CakeSpec(
      marks: [
        Mark(1.6, 1.76, Frosting.pink, MarkKind.dot, false),
        Mark(2.2, 2.36, Frosting.mint, MarkKind.dot, false),
        Mark(2.9, 3.6, Frosting.pink, MarkKind.band, false),
        Mark(4.1, 4.26, Frosting.mint, MarkKind.dot, false),
        Mark(4.7, 4.86, Frosting.pink, MarkKind.dot, false),
        Mark(5.24, 5.4, Frosting.mint, MarkKind.dot, false),
      ],
      bells: [],
      length: 6,
      ramp: 0,
    ),
  ),
  Lesson(
    'Bells',
    'Fig. D · When the bell rings, your bags swap sides.',
    CakeSpec(
      marks: [
        Mark(1.6, 2.4, Frosting.pink, MarkKind.band, false),
        Mark(3.4, 4.2, Frosting.pink, MarkKind.band, false),
        Mark(4.7, 5.4, Frosting.mint, MarkKind.band, false),
      ],
      bells: [3.0],
      length: 6,
      ramp: 0,
    ),
  ),
];

/// The looping practice strip of one lesson: a small [PipingRun] that
/// restarts when the cake ends. Grades only show here; nothing is saved.
class LessonStrip extends ChangeNotifier implements StripSource {
  LessonStrip(this.lesson) : run = PipingRun(lesson.cake);
  final Lesson lesson;
  PipingRun run;
  bool left = false, right = false;

  /// The last grade and when (seconds of [wall]).
  Grade? last;
  double lastWall = -10;
  double wall = 0;
  int neat = 0, fine = 0, blobs = 0, smudges = 0;
  PipeLoop? _loop;

  @override
  CakeSpec get stripCake => lesson.cake;
  @override
  double get stripTime => run.time;
  @override
  List<PipedRun> get stripPiped => run.piped;
  @override
  double get stripSlump => 0;

  void step(double dt) {
    wall += dt;
    run.setPads(left: left, right: right);
    final before = run.time;
    for (final e in run.advance(dt)) {
      last = e.grade;
      lastWall = wall;
      switch (e.grade) {
        case Grade.neat:
          neat++;
          Audio.instance.play(Sfx.neat);
          Haptics.neat();
        case Grade.fine:
          fine++;
          Audio.instance.play(Sfx.fine);
        case Grade.blob:
          blobs++;
          Audio.instance.play(Sfx.blob);
          Haptics.slip();
        case Grade.smudge:
          smudges++;
          Audio.instance.play(Sfx.smudge);
          Haptics.slip();
      }
    }
    for (final b in lesson.cake.bells) {
      if (b > before && b <= run.time + 1e-9) Audio.instance.play(Sfx.bell);
    }
    if (run.finished) run = PipingRun(lesson.cake);
    final loop = left && right ? PipeLoop.cream : (left ? PipeLoop.left : (right ? PipeLoop.right : null));
    if (loop != _loop) {
      _loop = loop;
      Audio.instance.setPipeLoop(loop);
    }
    notifyListeners();
  }

  void stopSound() {
    if (_loop != null) Audio.instance.setPipeLoop(null);
    _loop = null;
  }
}

/// Piping Lessons (GDD §6.14): four plates, each with a looping practice
/// strip, the thumb pads and live Neat / Fine / Blob feedback.
class PipingLessonsScreen extends StatefulWidget {
  const PipingLessonsScreen({super.key, this.initial = 0});
  final int initial;

  @override
  State<PipingLessonsScreen> createState() => PipingLessonsScreenState();
}

class PipingLessonsScreenState extends State<PipingLessonsScreen> with SingleTickerProviderStateMixin {
  late int index = widget.initial.clamp(0, lessons.length - 1);
  late LessonStrip strip = LessonStrip(lessons[index]);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final _pads = GlobalKey<ThumbPadsState>();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final dt = math.min(math.max((elapsed - _last).inMicroseconds / 1e6, 0.0), 1 / 30);
      _last = elapsed;
      strip.step(dt);
    })..start();
  }

  void _show(int i) {
    if (i < 0 || i >= lessons.length || i == index) return;
    _pads.currentState?.clear();
    strip.stopSound();
    final old = strip;
    setState(() {
      index = i;
      strip = LessonStrip(lessons[i]);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _ticker.dispose();
    strip.stopSound();
    strip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calm = calmMotion(context);
    final tip = StoreScope.of(context).equipped(PantryCategory.tips);
    final lesson = lessons[index];
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
              child: Row(
                children: [
                  const BackArrow(),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text('Piping Lessons', style: TypeScale.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Plate(
                title: lesson.title,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(lesson.line, style: TypeScale.body, maxLines: 3),
                    const SizedBox(height: 4),
                    Text('Try it on the strip below.', style: TypeScale.caption),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Opacity(
                    opacity: index > 0 ? 1 : 0.35,
                    child: IconCircleButton(icon: 'back', label: 'Previous lesson', onPressed: () => _show(index - 1)),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: strip,
                      builder: (context, _) => _Feedback(strip: strip, calm: calm),
                    ),
                  ),
                  Opacity(
                    opacity: index < lessons.length - 1 ? 1 : 0.35,
                    child: Transform.flip(
                      flipX: true,
                      child: IconCircleButton(icon: 'back', label: 'Next lesson', onPressed: () => _show(index + 1)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ClipRect(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final w = box.maxWidth, h = box.maxHeight;
                    const lineShare = 0.55;
                    return ThumbPads(
                      key: _pads,
                      zoneShare: 0.42,
                      onChanged: (l, r) {
                        strip.left = l;
                        strip.right = r;
                      },
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: CakeStripPainter(
                                  source: strip,
                                  tip: tip,
                                  dpPerSecond: 110,
                                  lineShare: lineShare,
                                  margin: 44,
                                  calm: calm,
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: ListenableBuilder(
                              listenable: strip,
                              builder: (context, _) => PipingBags(
                                width: w,
                                lineY: h * lineShare,
                                swap: bagSwapAt(strip.lesson.cake, strip.run.time, calm: calm),
                                piping: strip.run.currentFrosting,
                                calm: calm,
                                bagWidth: 44,
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: ListenableBuilder(
                              listenable: strip,
                              builder: (context, _) => PadHints(
                                visible: !strip.left && !strip.right,
                                leftColour: strip.run.leftColour,
                                rightColour: strip.run.rightColour,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.strip, required this.calm});
  final LessonStrip strip;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final g = strip.last;
    final age = strip.wall - strip.lastWall;
    final (word, colour) = switch (g) {
      Grade.neat => ('Neat!', Palette.mintDeep),
      Grade.fine => ('Fine', Palette.ink),
      Grade.blob => ('Blob', Palette.caramel),
      Grade.smudge => ('Smudge', Palette.caramel),
      null => ('', Palette.ink),
    };
    final pop = calm || age > 0.3 ? 1.0 : 0.85 + 0.15 * Curves.easeOutBack.transform(age / 0.3);
    TextSpan count(String w, int n) => TextSpan(
      children: [
        TextSpan(text: w, style: TypeScale.caption),
        TextSpan(
          text: ' $n',
          style: TypeScale.caption.copyWith(color: Palette.ink, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: Semantics(
            liveRegion: true,
            child: Transform.scale(
              scale: pop,
              child: Text(word, style: TypeScale.grade.copyWith(color: colour)),
            ),
          ),
        ),
        Text.rich(
          TextSpan(
            children: [
              count('Neat!', strip.neat),
              const TextSpan(text: '  ·  '),
              count('Fine', strip.fine),
              const TextSpan(text: '  ·  '),
              count('Blob', strip.blobs),
            ],
          ),
          style: TypeScale.caption,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
        ),
      ],
    );
  }
}
