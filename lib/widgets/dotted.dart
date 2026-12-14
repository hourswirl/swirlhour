import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// Draws [path] as round dots (the manual's dotted guide).
void paintDottedPath(Canvas canvas, Path path, {Color color = Palette.ink, double dot = 2.4, double gap = 6}) {
  final paint = Paint()..color = color;
  for (final ui.PathMetric m in path.computeMetrics()) {
    for (double d = 0; d < m.length; d += dot + gap) {
      final t = m.getTangentForOffset(d);
      if (t != null) canvas.drawCircle(t.position, dot / 2, paint);
    }
  }
}

/// A dotted rounded-rect outline around its child.
class DottedBox extends StatelessWidget {
  const DottedBox({super.key, required this.child, this.radius = 14, this.color = Palette.ink});
  final Widget child;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DottedRRect(radius, color),
        child: child,
      );
}

class _DottedRRect extends CustomPainter {
  _DottedRRect(this.radius, this.color);
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(1.5);
    paintDottedPath(canvas, Path()..addRRect(r), color: color);
  }

  @override
  bool shouldRepaint(_DottedRRect old) => old.radius != radius || old.color != color;
}

/// A horizontal dotted rule.
class DottedRule extends StatelessWidget {
  const DottedRule({super.key, this.color = Palette.ink, this.height = 6});
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _RulePainter(color)),
      );
}

class _RulePainter extends CustomPainter {
  _RulePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    paintDottedPath(canvas, Path()..moveTo(0, y)..lineTo(size.width, y), color: color);
  }

  @override
  bool shouldRepaint(_RulePainter old) => old.color != color;
}
