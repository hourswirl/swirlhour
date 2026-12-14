import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../engine/model.dart';
import '../../engine/rules.dart';
import '../../game/run_controller.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';
import '../../widgets/dotted.dart';
import '../../widgets/frosting_painter.dart';
import '../../widgets/icon_img.dart';

/// "{m}:{ss}" for the Lunch Rush clock.
String clockText(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

String cakesText(int n) => n == 1 ? '1 cake' : '$n cakes';

/// The top HUD bar (56 dp on a paper strip with a dotted bottom rule):
/// Whisk Break button, order progress (or the Lunch Rush clock), slump
/// meter and points.
class HudBar extends StatelessWidget {
  const HudBar({super.key, required this.c, required this.onWhisk, required this.calm});
  final RunController c;
  final VoidCallback onWhisk;
  final bool calm;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Palette.paper,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: Row(
            children: [
              const SizedBox(width: 4),
              IconCircleButton(icon: 'whisk', label: 'Whisk Break', onPressed: onWhisk),
              const SizedBox(width: 8),
              Expanded(
                child: c.rush != null
                    ? RushClock(c: c, calm: calm)
                    : Semantics(
                        label: 'Cake progress',
                        child: SizedBox(
                          height: 20,
                          child: RepaintBoundary(child: CustomPaint(painter: _ProgressPainter(c))),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              ListenableBuilder(
                listenable: c.hud,
                builder: (context, _) {
                  final h = c.hudValue;
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SlumpMeter(slips: h.slips, limit: h.slumpAt),
                      const SizedBox(height: 2),
                      Semantics(
                        label: '${h.points} points',
                        excludeSemantics: true,
                        child: Text('${h.points}', style: TypeScale.hud),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
        const DottedRule(height: 4),
      ],
    ),
  );
}

/// The thin bag-shaped order progress bar: it empties as the cake passes.
class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.c) : super(repaint: c);
  final RunController c;

  @override
  void paint(Canvas canvas, Size size) {
    final h = math.min(size.height, 14.0);
    final y = (size.height - h) / 2;
    // A piping-bag silhouette lying on its side: wide end left, tip right.
    Path bag(double w) => Path()
      ..moveTo(0, y + h * 0.15)
      ..quadraticBezierTo(0, y, h * 0.4, y)
      ..lineTo(w - h * 0.6, y + h * 0.3)
      ..lineTo(w, y + h * 0.5)
      ..lineTo(w - h * 0.6, y + h * 0.7)
      ..lineTo(h * 0.4, y + h)
      ..quadraticBezierTo(0, y + h, 0, y + h * 0.85)
      ..close();
    final outline = bag(size.width);
    final left = 1 - c.progress;
    canvas.save();
    canvas.clipPath(outline);
    final fill = Rect.fromLTWH(size.width * (1 - left), y, size.width * left, h);
    canvas.drawRect(fill, Paint()..color = Palette.pink);
    paintFrostingPattern(canvas, fill, Frosting.pink);
    canvas.restore();
    canvas.drawPath(
      outline,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ProgressPainter old) => old.c != c;
}

/// `limit` cake-slice icons; one crumbles per slip (shape + count).
class SlumpMeter extends StatelessWidget {
  const SlumpMeter({super.key, required this.slips, required this.limit});
  final int slips, limit;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Slump meter, $slips of $limit slices crumbled',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < limit; i++)
          Padding(
            padding: const EdgeInsets.only(left: 1),
            child: IconImg(i < slips ? 'slice_crumbled' : 'slice_whole', size: limit > 8 ? 14 : 18),
          ),
      ],
    ),
  );
}

/// Lunch Rush clock "0:23" with the cakes served beside it. In the last
/// 5 s the digits turn caramel and pulse each second (calm motion: colour
/// only).
class RushClock extends StatelessWidget {
  const RushClock({super.key, required this.c, required this.calm});
  final RunController c;
  final bool calm;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final secs = c.rush!.clock.ceil();
      final late = secs <= 5;
      final age = c.wall - c.clockTickWall;
      var scale = 1.0;
      if (late && !calm && age >= 0 && age < 0.2) {
        final p = age / 0.2;
        scale = 1 + 0.12 * math.sin(p * math.pi);
      }
      final served = c.rush!.served;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Semantics(
            label: 'Clock ${clockText(secs)}',
            excludeSemantics: true,
            child: Transform.scale(
              scale: scale,
              child: Text(
                clockText(secs),
                style: TypeScale.clock.copyWith(color: late ? Palette.caramel : Palette.ink),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              cakesText(served),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TypeScale.caption,
            ),
          ),
        ],
      );
    },
  );
}

/// "+7.4 s" floating up under the clock when a served cake adds time.
class TimeAddedFloat extends StatelessWidget {
  const TimeAddedFloat({super.key, required this.c, required this.calm});
  final RunController c;
  final bool calm;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final age = c.wall - c.timeAddedWall;
        final s = c.timeAdded;
        if (s == null || age < 0 || age > 1.2) return const SizedBox.shrink();
        final p = age / 1.2;
        return Transform.translate(
          offset: Offset(0, calm ? 0 : -24 * Curves.easeOutCubic.transform(p)),
          child: Opacity(
            opacity: (1 - p * p).clamp(0.0, 1.0),
            child: _Pill(
              child: Text('+${s.toStringAsFixed(1)} s', style: TypeScale.hud.copyWith(color: Palette.mintDeep)),
            ),
          ),
        );
      },
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: Palette.paper.withValues(alpha: 0.94), borderRadius: BorderRadius.circular(14)),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), child: child),
  );
}

/// "Flow ×n" on the left and the Sugar Rush gauge on the right, under the
/// HUD bar.
class FlowRow extends StatelessWidget {
  const FlowRow({super.key, required this.c, required this.calm});
  final RunController c;
  final bool calm;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    child: Row(
      children: [
        ListenableBuilder(
          listenable: c.hud,
          builder: (context, _) => _Pill(child: Text('Flow ×${c.hudValue.flow}', style: TypeScale.hud)),
        ),
        const Spacer(),
        ListenableBuilder(
          listenable: c.hud,
          builder: (context, _) => Semantics(
            label: c.hudValue.sugarRush
                ? 'Sugar Rush!'
                : 'Sugar Rush, ${c.hudValue.streak} of ${Rules.sugarRushStreak}',
            excludeSemantics: true,
            child: _Pill(
              child: SizedBox(
                width: 96,
                height: 20,
                child: RepaintBoundary(child: CustomPaint(painter: _SugarGaugePainter(c))),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 8 piped beads filling with the Neat streak; during a Sugar Rush a 6 s
/// countdown ring instead.
class _SugarGaugePainter extends CustomPainter {
  _SugarGaugePainter(this.c) : super(repaint: c);
  final RunController c;

  @override
  void paint(Canvas canvas, Size size) {
    final run = c.run;
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    if (run.sugarRush) {
      final share = (run.sugarRushLeft / Rules.sugarRushSeconds).clamp(0.0, 1.0);
      final r = size.height / 2 - 1;
      final cRing = Offset(size.width - r - 1, size.height / 2);
      canvas.drawCircle(cRing, r, Paint()..color = Palette.paperDeep);
      canvas.drawArc(
        Rect.fromCircle(center: cRing, radius: r - 3),
        -math.pi / 2,
        2 * math.pi * share,
        false,
        Paint()
          ..color = Palette.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(cRing, r, ink);
      // Golden sprinkles leading into the ring.
      for (var i = 0; i < 6; i++) {
        paintSprinkle(canvas, Offset(8 + i * 12.0, size.height / 2 + (i.isEven ? -4 : 4)), 'spr_hundreds', i, 5);
      }
      return;
    }
    final n = Rules.sugarRushStreak;
    final step = size.width / n;
    final r = math.min(step / 2 - 1.5, size.height / 2 - 1);
    for (var i = 0; i < n; i++) {
      final cc = Offset(step * (i + 0.5), size.height / 2);
      if (i < run.streak) {
        canvas.drawCircle(cc, r, Paint()..color = Palette.gold);
        canvas.drawCircle(cc, r, ink);
      } else {
        paintDottedPath(
          canvas,
          Path()..addOval(Rect.fromCircle(center: cc, radius: r - 0.5)),
          color: Palette.inkSoft,
          dot: 1.6,
          gap: 2.2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SugarGaugePainter old) => old.c != c;
}

const _sprinkleColours = [Palette.pink, Palette.mint, Palette.gold, Palette.cream, Palette.cherry];

/// One sprinkle of the equipped kind ([kind] = a Pantry sprinkles id) at
/// [c], size [s]; [i] picks the colour and angle.
void paintSprinkle(Canvas canvas, Offset c, String kind, int i, double s) {
  final colour = _sprinkleColours[i % _sprinkleColours.length];
  final fill = Paint()..color = colour;
  final ink = Paint()
    ..color = Palette.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(i * 1.1);
  switch (kind) {
    case 'spr_stars':
      final p = Path();
      for (var k = 0; k < 10; k++) {
        final a = k * math.pi / 5 - math.pi / 2;
        final r = k.isEven ? s : s * 0.45;
        final pt = Offset(math.cos(a) * r, math.sin(a) * r);
        k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      p.close();
      canvas.drawPath(p, Paint()..color = Palette.gold);
      canvas.drawPath(p, ink);
    case 'spr_hearts':
      final p = Path()
        ..moveTo(0, s * 0.8)
        ..cubicTo(-s * 1.2, -s * 0.1, -s * 0.5, -s, 0, -s * 0.3)
        ..cubicTo(s * 0.5, -s, s * 1.2, -s * 0.1, 0, s * 0.8)
        ..close();
      canvas.drawPath(p, Paint()..color = i.isEven ? Palette.pink : Palette.cherry);
      canvas.drawPath(p, ink);
    case 'spr_pearls':
      canvas.drawCircle(Offset.zero, s * 0.6, Paint()..color = Palette.cream);
      canvas.drawCircle(Offset.zero, s * 0.6, ink);
    default:
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: s * 1.8, height: s * 0.6),
        Radius.circular(s * 0.3),
      );
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, ink);
  }
  canvas.restore();
}

/// The golden sprinkle border during a Sugar Rush (wipes in clockwise over
/// 400 ms; calm motion: appears) and the bouncing "Sugar Rush!" banner.
class SugarRushFrame extends StatelessWidget {
  const SugarRushFrame({
    super.key,
    required this.c,
    required this.calm,
    required this.sprinkles,
    required this.bannerTop,
  });
  final RunController c;
  final bool calm;
  final String sprinkles;
  final double bannerTop;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final on = c.run.sugarRush && c.phase == RunPhase.running;
        final start = c.sugarStartWall;
        final age = start == null ? 99.0 : c.wall - start;
        final wipe = calm ? 1.0 : (age / 0.4).clamp(0.0, 1.0);
        return Stack(
          children: [
            if (on) Positioned.fill(child: CustomPaint(painter: _BorderPainter(wipe, sprinkles))),
            if (start != null && age < 1.6 && on)
              Positioned(
                top: bannerTop,
                left: 0,
                right: 0,
                child: Center(
                  child: _Banner(age: age, calm: calm),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.age, required this.calm});
  final double age;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final scale = calm ? 1.0 : 0.6 + 0.4 * Curves.easeOutBack.transform((age / 0.4).clamp(0.0, 1.0));
    final fade = age > 1.2 ? 1 - (age - 1.2) / 0.4 : 1.0;
    return Opacity(
      opacity: fade.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Palette.gold,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Palette.ink, width: 2),
            boxShadow: [
              BoxShadow(color: Palette.ink.withValues(alpha: 0.18), offset: const Offset(0, 3), blurRadius: 6),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Semantics(liveRegion: true, child: Text('Sugar Rush!', style: TypeScale.heading)),
          ),
        ),
      ),
    );
  }
}

class _BorderPainter extends CustomPainter {
  _BorderPainter(this.wipe, this.kind);
  final double wipe;
  final String kind;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRect((Offset.zero & size).deflate(7));
    canvas.drawPath(
      path,
      Paint()
        ..color = Palette.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    for (final m in path.computeMetrics()) {
      final end = m.length * wipe;
      var i = 0;
      for (double d = 0; d < end; d += 22, i++) {
        final t = m.getTangentForOffset(d);
        if (t == null) continue;
        paintSprinkle(canvas, t.position, kind, i, 4.5);
      }
    }
  }

  @override
  bool shouldRepaint(_BorderPainter old) => old.wipe != wipe || old.kind != kind;
}

/// Grade pop-ups near the line: "Neat!", "Fine", "Blob", "Smudge"; 0.6 s,
/// rising 24 dp (calm motion: fade in place). Neat scales 0.8 → 1.1 → 1 and
/// bursts a few equipped sprinkles.
class GradePops extends StatelessWidget {
  const GradePops({
    super.key,
    required this.c,
    required this.lineY,
    required this.width,
    required this.calm,
    required this.sprinkles,
  });
  final RunController c;
  final double lineY;
  final double width;
  final bool calm;
  final String sprinkles;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: c,
      builder: (context, _) => Stack(children: [for (final p in c.pops) _pop(p)]),
    ),
  );

  Widget _pop(GradePop p) {
    final age = c.wall - p.born;
    final t = (age / 0.6).clamp(0.0, 1.0);
    final x = width * const [0.5, 0.36, 0.64][p.id % 3];
    final rise = calm ? 0.0 : 24 * Curves.easeOutCubic.transform(t);
    var scale = 1.0;
    if (p.grade == Grade.neat && !calm) {
      scale = t < 0.25 ? 0.8 + 0.3 * (t / 0.25) : (t < 0.45 ? 1.1 - 0.1 * ((t - 0.25) / 0.2) : 1.0);
    }
    final opacity = t < 0.65 ? 1.0 : 1 - (t - 0.65) / 0.35;
    final (word, colour) = switch (p.grade) {
      Grade.neat => ('Neat!', Palette.mintDeep),
      Grade.fine => ('Fine', Palette.ink),
      Grade.blob => ('Blob', Palette.caramel),
      Grade.smudge => ('Smudge', Palette.caramel),
    };
    return Positioned(
      key: ValueKey(p.id),
      left: x - 70,
      width: 140,
      top: lineY - 96 - rise,
      height: 60,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (p.grade == Grade.neat && !calm)
              Positioned.fill(child: CustomPaint(painter: _BurstPainter(t, sprinkles, p.id, p.golden))),
            Transform.scale(
              scale: scale,
              child: _Pill(
                child: Text(word, style: TypeScale.grade.copyWith(color: colour)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.kind, this.seed, this.golden);
  final double t;
  final String kind;
  final int seed;
  final bool golden;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final n = golden ? 9 : 6;
    final reach = 30 + 26 * Curves.easeOutCubic.transform(t);
    for (var i = 0; i < n; i++) {
      final a = (i / n) * 2 * math.pi + seed * 0.7;
      final pos = c + Offset(math.cos(a) * reach * 1.4, math.sin(a) * reach * 0.8);
      paintSprinkle(canvas, pos, kind, i + seed, 4.5);
    }
    if (golden) paintGoldenCherry(canvas, c + Offset(0, -reach * 0.9), 7);
  }

  @override
  bool shouldRepaint(_BurstPainter old) => true;
}
