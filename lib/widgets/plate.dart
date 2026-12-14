import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/type.dart';

/// A manual plate: paperDeep panel, thin ink rule, corner registration ticks,
/// optional "Fig. n · Title" header line (inline, never an eyebrow).
class Plate extends StatelessWidget {
  const Plate({
    super.key,
    required this.child,
    this.fig,
    this.title,
    this.tilt = 0,
    this.padding = const EdgeInsets.all(16),
    this.color = Palette.paperDeep,
  });

  final Widget child;
  final String? fig;
  final String? title;

  /// Degrees (±1 on scenes).
  final double tilt;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final header = (fig != null || title != null)
        ? Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(
              TextSpan(children: [
                if (fig != null) TextSpan(text: 'Fig. $fig  ·  ', style: TypeScale.caption),
                if (title != null) TextSpan(text: title, style: TypeScale.heading),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          )
        : null;
    final body = CustomPaint(
      painter: _PlatePainter(color),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [?header, child],
        ),
      ),
    );
    return tilt == 0 ? body : Transform.rotate(angle: tilt * math.pi / 180, child: body);
  }
}

class _PlatePainter extends CustomPainter {
  _PlatePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));
    canvas.drawRRect(r, Paint()..color = color);
    canvas.drawRRect(
        r.deflate(0.75),
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    // registration ticks at the corners
    final tick = Paint()
      ..color = Palette.ink
      ..strokeWidth = 1.2;
    const l = 7.0, o = 5.0;
    for (final c in [
      const Offset(o, o),
      Offset(size.width - o, o),
      Offset(o, size.height - o),
      Offset(size.width - o, size.height - o),
    ]) {
      canvas.drawLine(c.translate(-l / 2, 0), c.translate(l / 2, 0), tick);
      canvas.drawLine(c.translate(0, -l / 2), c.translate(0, l / 2), tick);
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.color != color;
}
