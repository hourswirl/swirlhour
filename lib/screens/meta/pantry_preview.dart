import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/pantry_catalog.dart';
import '../../engine/model.dart';
import '../../theme/palette.dart';
import '../../widgets/frosting_painter.dart';

/// What a Pantry item looks like, sitting on its shelf: the nozzle and a
/// sample of piping for tips, the stand art for stands, a scatter of the
/// sprinkle for sprinkles, the awning art for awnings.
class PantryPreview extends StatelessWidget {
  const PantryPreview({super.key, required this.item, this.height = 84});
  final PantryItem item;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: ExcludeSemantics(child: _body()),
  );

  Widget _body() => switch (item.category) {
    PantryCategory.tips => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 2, child: _art('nozzle_${item.id.substring(4)}', BoxFit.contain)),
        const SizedBox(width: 4),
        Expanded(flex: 3, child: CustomPaint(painter: _TipSample(item.id))),
      ],
    ),
    PantryCategory.stands => _art(item.id, BoxFit.contain, alignment: Alignment.bottomCenter),
    PantryCategory.sprinkles => CustomPaint(painter: _SprinklePainter(item.id)),
    PantryCategory.awnings => ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: _art('awning_${item.id.substring(4)}', BoxFit.cover, alignment: Alignment.topCenter),
    ),
  };

  Widget _art(String name, BoxFit fit, {Alignment alignment = Alignment.center}) => Image.asset(
    'assets/art/$name.png',
    fit: fit,
    alignment: alignment,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );
}

/// Three short piped runs in the tip's style (shared frosting painter).
class _TipSample extends CustomPainter {
  _TipSample(this.tip);
  final String tip;

  @override
  void paint(Canvas canvas, Size size) {
    const runs = [Frosting.pink, Frosting.cream, Frosting.mint];
    final h = math.min(18.0, (size.height - 16) / 3);
    final top = (size.height - (h * 3 + 16)) / 2;
    for (int i = 0; i < runs.length; i++) {
      final r = Rect.fromLTWH(2, top + i * (h + 8), size.width - 4, h);
      paintPipedRun(canvas, r, runs[i], tip);
    }
  }

  @override
  bool shouldRepaint(_TipSample old) => old.tip != tip;
}

/// A loose pile of sprinkles in a little bowl line, drawn in code.
class _SprinklePainter extends CustomPainter {
  _SprinklePainter(this.id);
  final String id;

  static const _fills = [Palette.pink, Palette.mint, Palette.gold, Palette.cream];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(id.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0xffff));
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final cx = size.width / 2, base = size.height - 6;
    final w = math.min(size.width * 0.8, 130.0);
    // a heap: points fall inside a half-ellipse sitting on the shelf
    for (int i = 0; i < 26; i++) {
      final a = rnd.nextDouble() * math.pi;
      final rr = math.sqrt(rnd.nextDouble());
      final p = Offset(cx + math.cos(a) * rr * w / 2, base - math.sin(a) * rr * (size.height - 14));
      final fill = Paint()..color = _fills[i % _fills.length];
      final turn = rnd.nextDouble() * math.pi;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(turn);
      final path = switch (id) {
        'spr_stars' => _star(5.5),
        'spr_hearts' => _heart(6),
        'spr_pearls' => Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 4.2)),
        _ =>
          Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -1.8, 12, 3.6), const Radius.circular(2))),
      };
      canvas.drawPath(path, id == 'spr_pearls' ? (Paint()..color = Palette.cream) : fill);
      canvas.drawPath(path, ink);
      canvas.restore();
    }
  }

  Path _star(double r) {
    final p = Path();
    for (int i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final d = i.isEven ? r : r * 0.45;
      final o = Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  Path _heart(double s) => Path()
    ..moveTo(0, s * 0.8)
    ..cubicTo(-s * 1.2, -s * 0.1, -s * 0.5, -s * 0.9, 0, -s * 0.3)
    ..cubicTo(s * 0.5, -s * 0.9, s * 1.2, -s * 0.1, 0, s * 0.8)
    ..close();

  @override
  bool shouldRepaint(_SprinklePainter old) => old.id != id;
}
