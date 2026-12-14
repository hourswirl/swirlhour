import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import 'dotted.dart';

/// One rating swirl: a piped spiral of beads when earned, a dotted circle
/// when not.
class Swirl extends StatelessWidget {
  const Swirl({super.key, required this.earned, this.size = 28, this.progress = 1});
  final bool earned;
  final double size;

  /// 0..1 for the piping-in animation on results.
  final double progress;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size, height: size, child: CustomPaint(painter: SwirlPainter(earned: earned, progress: progress)));
}

class SwirlPainter extends CustomPainter {
  SwirlPainter({required this.earned, this.progress = 1});
  final bool earned;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    if (!earned) {
      paintDottedPath(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: r * 0.82)),
          color: Palette.inkSoft, dot: math.max(1.6, r * 0.12), gap: math.max(3, r * 0.28));
      return;
    }
    final fill = Paint()..color = Palette.pink;
    final line = Paint()
      ..color = Palette.pinkDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, r * 0.09);
    const beads = 8;
    final shown = (beads * progress).ceil().clamp(0, beads);
    for (int i = 0; i < shown; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / beads;
      final p = c + Offset(math.cos(a), math.sin(a)) * r * 0.52;
      canvas.drawCircle(p, r * 0.36, fill);
      canvas.drawCircle(p, r * 0.36, line);
    }
    if (progress >= 1) {
      canvas.drawCircle(c, r * 0.34, fill);
      canvas.drawCircle(c, r * 0.34, line);
      canvas.drawCircle(c, r * 0.1, Paint()..color = Palette.pinkDeep);
    }
  }

  @override
  bool shouldRepaint(SwirlPainter old) => old.earned != earned || old.progress != progress;
}

/// Three swirls in a row.
class SwirlRow extends StatelessWidget {
  const SwirlRow({super.key, required this.stars, this.size = 24, this.spacing = 4});
  final int stars;
  final double size;
  final double spacing;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$stars of 3 swirls',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: spacing),
              Swirl(earned: i < stars, size: size),
            ],
          ],
        ),
      );
}
