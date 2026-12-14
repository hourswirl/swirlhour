import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../engine/model.dart';
import '../engine/rules.dart';
import '../theme/palette.dart';
import 'dotted.dart';

/// Shared frosting renderer (DESIGN_LANGUAGE "Drawn in code"): frosting
/// fills with their patterns, piped runs in the six tip styles, dotted mark
/// guides, golden cherries, bell markers, the Order Card sketch strip and a
/// finished cake on its stand.
///
/// Frosting is never colour alone: pink = 45° stripes (pinkDeep, 6 dp
/// pitch), mint = dot grid (mintDeep, 7 dp pitch), cream = plain with an ink
/// outline.

Color frostingColor(Frosting f) => switch (f) {
      Frosting.pink => Palette.pink,
      Frosting.mint => Palette.mint,
      Frosting.cream => Palette.cream,
      Frosting.none => Palette.sponge,
    };

Color frostingDeep(Frosting f) => switch (f) {
      Frosting.pink => Palette.pinkDeep,
      Frosting.mint => Palette.mintDeep,
      _ => Palette.ink,
    };

/// The pattern of [f] over [bounds], drawn inside the current clip.
/// [alpha] fades it (guides use a faint pattern).
void paintFrostingPattern(Canvas canvas, Rect bounds, Frosting f, {double alpha = 1}) {
  switch (f) {
    case Frosting.pink:
      final p = Paint()
        ..color = Palette.pinkDeep.withValues(alpha: 0.55 * alpha)
        ..strokeWidth = 1.8;
      const pitch = 6.0;
      // 45° stripes anchored to the rect, so they travel with it.
      final span = bounds.width + bounds.height;
      for (double d = 0; d <= span; d += pitch) {
        canvas.drawLine(
          Offset(bounds.left + d, bounds.top),
          Offset(bounds.left + d - bounds.height, bounds.bottom),
          p,
        );
      }
    case Frosting.mint:
      final p = Paint()..color = Palette.mintDeep.withValues(alpha: 0.7 * alpha);
      const pitch = 7.0;
      var row = 0;
      for (double y = bounds.top + pitch / 2; y < bounds.bottom + pitch; y += pitch, row++) {
        final shift = row.isOdd ? pitch / 2 : 0.0;
        for (double x = bounds.left + pitch / 2 + shift - pitch; x < bounds.right + pitch; x += pitch) {
          canvas.drawCircle(Offset(x, y), 1.3, p);
        }
      }
    case Frosting.cream:
    case Frosting.none:
      break;
  }
}

/// Fill [rect] with a frosting: colour + pattern (pink stripes, mint dots,
/// cream plain) + deep outline.
void paintFrostingFill(Canvas canvas, Rect rect, Frosting f, {double radius = 6}) {
  if (rect.isEmpty) return;
  final r = math.min(radius, math.min(rect.width, rect.height) / 2);
  final rr = RRect.fromRectAndRadius(rect, Radius.circular(r));
  canvas.drawRRect(rr, Paint()..color = frostingColor(f));
  if (f == Frosting.pink || f == Frosting.mint) {
    canvas.save();
    canvas.clipRRect(rr);
    paintFrostingPattern(canvas, rect, f);
    canvas.restore();
  }
  canvas.drawRRect(
      rr.deflate(0.75),
      Paint()
        ..color = frostingDeep(f)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5);
}

/// Paint one piped run (what the player piped) in the tip style [tip]
/// (`tip_round`, `tip_star`, `tip_petal`, `tip_ruffle`, `tip_basket`,
/// `tip_leaf`). The tube runs along the rect's longer side. Unknown tips
/// draw as round.
void paintPipedRun(Canvas canvas, Rect rect, Frosting f, String tip) {
  if (f == Frosting.none || rect.isEmpty) return;
  // Work in a frame where the tube runs along x.
  final horizontal = rect.width >= rect.height;
  canvas.save();
  canvas.translate(rect.left, rect.top);
  final double len, thick;
  if (horizontal) {
    len = rect.width;
    thick = rect.height;
  } else {
    canvas.translate(rect.width, 0);
    canvas.rotate(math.pi / 2);
    len = rect.height;
    thick = rect.width;
  }
  final box = Rect.fromLTWH(0, 0, len, thick);
  if (thick < 4 || len < 4) {
    canvas.drawRect(box, Paint()..color = frostingDeep(f));
    canvas.restore();
    return;
  }
  switch (tip) {
    case 'tip_star':
      _tipStar(canvas, box, f);
    case 'tip_petal':
      _tipChain(canvas, box, f, leaf: false);
    case 'tip_ruffle':
      _tipRuffle(canvas, box, f);
    case 'tip_basket':
      _tipBasket(canvas, box, f);
    case 'tip_leaf':
      _tipChain(canvas, box, f, leaf: true);
    default:
      _tipRound(canvas, box, f);
  }
  canvas.restore();
}

Paint _outline(Frosting f, [double w = 1.6]) => Paint()
  ..color = frostingDeep(f)
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

void _fillPath(Canvas canvas, Path path, Rect box, Frosting f) {
  canvas.drawPath(path, Paint()..color = frostingColor(f));
  canvas.save();
  canvas.clipPath(path);
  paintFrostingPattern(canvas, box, f);
  canvas.restore();
}

void _highlight(Canvas canvas, Rect box, {double at = 0.28}) {
  final y = box.top + box.height * at;
  final inset = math.min(box.height * 0.5, box.width * 0.2);
  canvas.drawLine(
    Offset(box.left + inset, y),
    Offset(box.right - inset, y),
    Paint()
      ..color = Palette.cream.withValues(alpha: 0.75)
      ..strokeWidth = math.max(1.2, box.height * 0.08)
      ..strokeCap = StrokeCap.round,
  );
}

/// Round: a smooth tube with a highlight line.
void _tipRound(Canvas canvas, Rect box, Frosting f) {
  final rr = RRect.fromRectAndRadius(box, Radius.circular(math.min(box.height / 2, 10)));
  final path = Path()..addRRect(rr);
  _fillPath(canvas, path, box, f);
  _highlight(canvas, box);
  canvas.drawRRect(rr.deflate(0.8), _outline(f));
}

/// Star: a ridged tube (5 ridges).
void _tipStar(Canvas canvas, Rect box, Frosting f) {
  final rr = RRect.fromRectAndRadius(box, Radius.circular(math.min(box.height / 2, 6)));
  _fillPath(canvas, Path()..addRRect(rr), box, f);
  final ridge = _outline(f, 1.2)..color = frostingDeep(f).withValues(alpha: 0.6);
  final inset = math.min(box.height / 2, 6.0);
  for (var i = 1; i < 5; i++) {
    final y = box.top + box.height * i / 5;
    canvas.drawLine(Offset(box.left + inset * 0.6, y), Offset(box.right - inset * 0.6, y), ridge);
  }
  _highlight(canvas, box, at: 0.1);
  canvas.drawRRect(rr.deflate(0.8), _outline(f));
}

/// Ruffle: a wavy top and bottom edge.
void _tipRuffle(Canvas canvas, Rect box, Frosting f) {
  final amp = math.min(box.height * 0.14, 3.0);
  const wave = 10.0;
  final path = Path()..moveTo(box.left, box.top + amp);
  for (double x = box.left; x <= box.right; x += 2) {
    path.lineTo(x, box.top + amp + amp * math.sin((x - box.left) / wave * 2 * math.pi));
  }
  path.lineTo(box.right, box.bottom - amp);
  for (double x = box.right; x >= box.left; x -= 2) {
    path.lineTo(x, box.bottom - amp - amp * math.sin((x - box.left) / wave * 2 * math.pi + math.pi));
  }
  path.close();
  _fillPath(canvas, path, box, f);
  _highlight(canvas, box, at: 0.35);
  canvas.drawPath(path, _outline(f));
}

/// Basket weave: woven over-under hatching.
void _tipBasket(Canvas canvas, Rect box, Frosting f) {
  final rr = RRect.fromRectAndRadius(box, const Radius.circular(3));
  _fillPath(canvas, Path()..addRRect(rr), box, f);
  canvas.save();
  canvas.clipRRect(rr);
  final hatch = _outline(f, 1.3)..color = frostingDeep(f).withValues(alpha: 0.75);
  final cell = math.max(6.0, math.min(box.height / 2, 10.0));
  var row = 0;
  for (double y = box.top; y < box.bottom; y += cell, row++) {
    var col = 0;
    for (double x = box.left; x < box.right; x += cell, col++) {
      final over = (row + col).isEven;
      if (over) {
        for (var k = 1; k < 3; k++) {
          final yy = y + cell * k / 3;
          canvas.drawLine(Offset(x + 1, yy), Offset(x + cell - 1, yy), hatch);
        }
      } else {
        for (var k = 1; k < 3; k++) {
          final xx = x + cell * k / 3;
          canvas.drawLine(Offset(xx, y + 1), Offset(xx, y + cell - 1), hatch);
        }
      }
    }
  }
  canvas.restore();
  canvas.drawRRect(rr.deflate(0.8), _outline(f));
}

/// Petal (overlapping scallops) or Leaf (a chain of leaves).
void _tipChain(Canvas canvas, Rect box, Frosting f, {required bool leaf}) {
  final h = box.height;
  final step = leaf ? h * 0.9 : h * 0.62;
  final count = math.max(1, ((box.width - h) / step).ceil() + 1);
  final realStep = count > 1 ? (box.width - h) / (count - 1) : 0.0;
  final shapes = <Path>[];
  for (var i = 0; i < count; i++) {
    final x = box.left + i * realStep;
    final cell = Rect.fromLTWH(x, box.top, math.min(h, box.width), h);
    if (leaf) {
      final c = cell.center;
      final p = Path()
        ..moveTo(cell.left, c.dy)
        ..quadraticBezierTo(c.dx, cell.top - h * 0.1, cell.right, c.dy)
        ..quadraticBezierTo(c.dx, cell.bottom + h * 0.1, cell.left, c.dy)
        ..close();
      shapes.add(p);
    } else {
      shapes.add(Path()..addOval(cell));
    }
  }
  for (final p in shapes) {
    _fillPath(canvas, p, box, f);
    canvas.drawPath(p, _outline(f, 1.4));
    if (leaf) {
      final b = p.getBounds();
      canvas.drawLine(Offset(b.left + b.width * 0.18, b.center.dy), Offset(b.right - b.width * 0.18, b.center.dy),
          _outline(f, 1.0)..color = frostingDeep(f).withValues(alpha: 0.7));
    }
  }
}

/// Paint the dotted guide of an upcoming mark: a faint pattern inside a
/// dotted outline (a band) or a dotted circle (a dot), plus its golden
/// cherry.
void paintMarkGuide(Canvas canvas, Rect rect, Mark mark) {
  final deep = frostingDeep(mark.frosting);
  if (mark.kind == MarkKind.dot) {
    final r = math.max(6.0, math.min(rect.width / 2, math.max(rect.height / 2, 10.0)));
    final circle = Rect.fromCircle(center: rect.center, radius: r);
    canvas.drawOval(circle, Paint()..color = Palette.cream.withValues(alpha: 0.55));
    canvas.drawOval(circle, Paint()..color = frostingColor(mark.frosting).withValues(alpha: 0.3));
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    paintFrostingPattern(canvas, circle, mark.frosting, alpha: 0.45);
    canvas.restore();
    paintDottedPath(canvas, Path()..addOval(circle), color: deep, dot: 2.4, gap: 3.2);
  } else {
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(math.min(6, math.min(rect.width, rect.height) / 2)));
    canvas.drawRRect(rr, Paint()..color = Palette.cream.withValues(alpha: 0.55));
    canvas.drawRRect(rr, Paint()..color = frostingColor(mark.frosting).withValues(alpha: 0.22));
    canvas.save();
    canvas.clipRRect(rr);
    paintFrostingPattern(canvas, rect, mark.frosting, alpha: 0.4);
    canvas.restore();
    paintDottedPath(canvas, Path()..addRRect(rr.deflate(1.2)), color: deep, dot: 2.4, gap: 4);
  }
  if (mark.golden) {
    final r = math.max(5.0, math.min(10.0, math.min(rect.height, rect.width) * 0.32));
    paintGoldenCherry(canvas, Offset(rect.right - r * 2.2, rect.center.dy), r);
  }
}

/// A golden cherry of radius [r] centred at [c] (gold fill, ink outline,
/// a stem and a shine).
void paintGoldenCherry(Canvas canvas, Offset c, double r) {
  final ink = Paint()
    ..color = Palette.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.2, r * 0.18)
    ..strokeCap = StrokeCap.round;
  final stem = Path()
    ..moveTo(c.dx, c.dy - r * 0.8)
    ..quadraticBezierTo(c.dx + r * 0.2, c.dy - r * 1.7, c.dx + r * 0.9, c.dy - r * 1.9);
  canvas.drawPath(stem, ink);
  canvas.drawCircle(c, r, Paint()..color = Palette.gold);
  canvas.drawCircle(c, r, ink);
  canvas.drawCircle(c.translate(-r * 0.35, -r * 0.35), r * 0.22, Paint()..color = Palette.cream);
}

/// A bag-swap bell marker: a dashed ink line across [left]..[right] at [y]
/// with a small bell drawn at the left end.
void paintBellMarker(Canvas canvas, double y, double left, double right, {double size = 18}) {
  final dash = Paint()
    ..color = Palette.ink
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;
  for (double x = left + size + 6; x < right; x += 10) {
    canvas.drawLine(Offset(x, y), Offset(math.min(x + 5, right), y), dash);
  }
  paintBell(canvas, Offset(left + size / 2 + 2, y), size);
}

/// A small bell of height [size] centred at [c] (gold body, ink outline).
void paintBell(Canvas canvas, Offset c, double size) {
  final h = size, w = size * 0.95;
  final top = c.dy - h / 2;
  final body = Path()
    ..moveTo(c.dx - w * 0.5, top + h * 0.8)
    ..quadraticBezierTo(c.dx - w * 0.38, top + h * 0.62, c.dx - w * 0.34, top + h * 0.4)
    ..quadraticBezierTo(c.dx - w * 0.3, top + h * 0.12, c.dx, top + h * 0.12)
    ..quadraticBezierTo(c.dx + w * 0.3, top + h * 0.12, c.dx + w * 0.34, top + h * 0.4)
    ..quadraticBezierTo(c.dx + w * 0.38, top + h * 0.62, c.dx + w * 0.5, top + h * 0.8)
    ..close();
  final ink = Paint()
    ..color = Palette.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.2, size * 0.08)
    ..strokeJoin = StrokeJoin.round;
  canvas.drawPath(body, Paint()..color = Palette.gold);
  canvas.drawPath(body, ink);
  canvas.drawCircle(Offset(c.dx, top + h * 0.88), h * 0.09, Paint()..color = Palette.ink);
  canvas.drawCircle(Offset(c.dx, top + h * 0.07), h * 0.07, ink);
}

/// Height of cake time [t] on a cake strip (GDD §2.5), in units of
/// [dpPerSecond]: `y(t) = v * (t + ramp * (t - LEAD_IN)^2 / (2 * length))`
/// after the lead-in.
double cakeHeightAt(CakeSpec cake, double t, {double dpPerSecond = Rules.scrollDpPerSecond}) {
  var y = t;
  if (t > Rules.leadIn && cake.length > 0 && cake.ramp != 0) {
    final d = t - Rules.leadIn;
    y += cake.ramp * d * d / (2 * cake.length);
  }
  return dpPerSecond * y;
}

/// The Order Card's tall sketch strip of a whole cake (marks, cherries,
/// bells). The cake's start is at the bottom, like the cake on the
/// turntable.
class CakeSketch extends StatelessWidget {
  const CakeSketch({super.key, required this.cake, this.width = 72, this.height = 360});
  final CakeSpec cake;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(painter: _SketchPainter(cake)),
      );
}

class _SketchPainter extends CustomPainter {
  _SketchPainter(this.cake);
  final CakeSpec cake;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    final rr = RRect.fromRectAndRadius(body, const Radius.circular(8));
    canvas.drawRRect(rr, Paint()..color = Palette.sponge);
    final total = cakeHeightAt(cake, cake.endTime, dpPerSecond: 1);
    if (total <= 0) {
      canvas.drawRRect(rr, _ink(1.5));
      return;
    }
    double yOf(double t) => body.bottom - body.height * cakeHeightAt(cake, t, dpPerSecond: 1) / total;
    final inset = math.max(4.0, body.width * 0.1);
    canvas.save();
    canvas.clipRRect(rr);
    for (final m in cake.marks) {
      final top = yOf(m.t1), bottom = yOf(m.t0);
      final r = Rect.fromLTRB(body.left + inset, top, body.right - inset, math.max(bottom, top + 2));
      if (m.kind == MarkKind.dot) {
        final rad = math.max(3.0, math.min(r.width / 4, 6.0));
        final circle = Rect.fromCircle(center: r.center, radius: rad);
        canvas.drawOval(circle, Paint()..color = frostingColor(m.frosting));
        canvas.drawOval(circle, _ink(1.0)..color = frostingDeep(m.frosting));
      } else {
        paintFrostingFill(canvas, r, m.frosting, radius: 2);
      }
      if (m.golden) {
        final cr = math.max(2.5, math.min(5.0, r.height * 0.4));
        paintGoldenCherry(canvas, Offset(r.right - cr * 1.6, r.center.dy), cr);
      }
    }
    for (final b in cake.bells) {
      final y = yOf(b);
      paintBellMarker(canvas, y, body.left + 1, body.right - 2, size: math.min(12, body.width * 0.22));
    }
    canvas.restore();
    paintDottedPath(canvas, Path()..addRRect(rr), color: Palette.ink, dot: 1.8, gap: 3.5);
  }

  Paint _ink(double w) => Paint()
    ..color = Palette.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = w;

  @override
  bool shouldRepaint(_SketchPainter old) => !identical(old.cake, cake);
}

/// A finished cake drawn from its recording, standing on [stand]
/// (`assets/art/<stand>.png`, a plain plate drawn in code if missing). The
/// recording is drawn with the record's own [tip]. [slumped] draws the cake
/// sunk and widened.
class PipedCake extends StatelessWidget {
  const PipedCake({
    super.key,
    required this.runs,
    required this.endTime,
    this.tip = 'tip_round',
    this.stand = 'stand_plate',
    this.height = 220,
    this.slumped = false,
  });
  final List<PipedRun> runs;
  final double endTime;
  final String tip;
  final String stand;
  final double height;
  final bool slumped;

  @override
  Widget build(BuildContext context) {
    final width = height * 0.62;
    // stand_*.png is 600x300; the cake's base sits on the plate top at
    // y ~= 50, centred.
    final standH = width / 2;
    final baseY = height - standH + standH * 50 / 300;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: standH,
          child: Image.asset(
            'assets/art/$stand.png',
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => CustomPaint(painter: _PlainStandPainter()),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(painter: _PipedCakePainter(runs, endTime, tip, baseY, slumped)),
        ),
      ]),
    );
  }
}

class _PlainStandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final top = Rect.fromLTWH(size.width * 0.05, size.height * 0.1, size.width * 0.9, size.height * 0.14);
    final col = Rect.fromLTWH(size.width * 0.44, top.bottom, size.width * 0.12, size.height * 0.55);
    final foot = Rect.fromLTWH(size.width * 0.3, col.bottom, size.width * 0.4, size.height * 0.12);
    for (final r in [col, foot, top]) {
      final o = RRect.fromRectAndRadius(r, const Radius.circular(4));
      canvas.drawRRect(o, Paint()..color = Palette.cream);
      canvas.drawRRect(o, ink);
    }
  }

  @override
  bool shouldRepaint(_PlainStandPainter old) => false;
}

class _PipedCakePainter extends CustomPainter {
  _PipedCakePainter(this.runs, this.endTime, this.tip, this.baseY, this.slumped);
  final List<PipedRun> runs;
  final double endTime;
  final String tip;
  final double baseY;
  final bool slumped;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.66;
    final top = size.height * 0.04;
    final body = Rect.fromLTRB((size.width - w) / 2, top, (size.width + w) / 2, baseY);
    canvas.save();
    if (slumped) {
      // Sunk 30% and widened, leaning a little: the end of the slump.
      final anchor = Offset(body.center.dx, baseY);
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(-0.04);
      canvas.scale(1.14, 0.7);
      canvas.translate(-anchor.dx, -anchor.dy);
    }
    final rr = RRect.fromRectAndCorners(body,
        topLeft: Radius.circular(w * 0.12), topRight: Radius.circular(w * 0.12), bottomLeft: const Radius.circular(3), bottomRight: const Radius.circular(3));
    canvas.drawRRect(rr, Paint()..color = Palette.sponge);
    // sponge layers
    final layer = Paint()
      ..color = Palette.board.withValues(alpha: 0.18)
      ..strokeWidth = 1;
    for (double y = body.bottom - 14; y > body.top + 10; y -= 18) {
      canvas.drawLine(Offset(body.left + 3, y), Offset(body.right - 3, y), layer);
    }
    if (endTime > 0) {
      final inner = body.deflate(3);
      canvas.save();
      canvas.clipRRect(rr);
      for (final r in runs) {
        if (r.frosting == Frosting.none) continue;
        final y0 = inner.bottom - inner.height * (r.t1 / endTime).clamp(0.0, 1.0);
        final y1 = inner.bottom - inner.height * (r.t0 / endTime).clamp(0.0, 1.0);
        if (y1 - y0 < 0.5) continue;
        paintPipedRun(canvas, Rect.fromLTRB(inner.left, y0, inner.right, y1), r.frosting, tip);
      }
      canvas.restore();
    }
    canvas.drawRRect(
        rr,
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PipedCakePainter old) =>
      !identical(old.runs, runs) || old.endTime != endTime || old.tip != tip || old.baseY != baseY || old.slumped != slumped;
}
