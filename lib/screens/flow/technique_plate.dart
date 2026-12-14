import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/model.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';
import '../../widgets/dotted.dart';
import '../../widgets/frosting_painter.dart';
import '../../widgets/plate.dart';

/// The technique plate shown the first time order 1, 10, 21 or 33 is opened
/// (GDD §4, §6.4): a small animated diagram, the Fig. line and "Got it".
class TechniquePlate extends StatelessWidget {
  const TechniquePlate({super.key, required this.figure, required this.line, required this.onGotIt});

  /// 'A'..'D'.
  final String figure;

  /// The instruction (copy sheet), without the "Fig. X · " prefix.
  final String line;
  final VoidCallback onGotIt;

  @override
  Widget build(BuildContext context) => Plate(
    tilt: -0.6,
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        TechniqueDiagram(figure: figure, width: 76, height: 112),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Fig. $figure · ', style: TypeScale.caption.copyWith(fontSize: 14)),
                    TextSpan(
                      text: line,
                      style: TypeScale.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                maxLines: 4,
              ),
              const SizedBox(height: 8),
              CherryButton(label: 'Got it', onPressed: onGotIt),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Fig. A–D as a looping diagram: a sponge strip scrolls down past the
/// piping line; the two thumb circles fill when that thumb should press.
/// Calm motion shows one still frame.
class TechniqueDiagram extends StatefulWidget {
  const TechniqueDiagram({super.key, required this.figure, this.width = 76, this.height = 112});
  final String figure;
  final double width;
  final double height;

  @override
  State<TechniqueDiagram> createState() => _TechniqueDiagramState();
}

class _TechniqueDiagramState extends State<TechniqueDiagram> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_DiagramPainter.period * 1000).round()),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (calmMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calm = calmMotion(context);
    return Semantics(
      label: 'Fig. ${widget.figure}',
      image: true,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(
              painter: _DiagramPainter(
                widget.figure,
                calm ? _DiagramPainter.stillTime(widget.figure) : _c.value * _DiagramPainter.period,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _M {
  const _M(this.t0, this.t1, this.f, {this.dot = false});
  final double t0, t1;
  final Frosting f;
  final bool dot;
}

class _DiagramPainter extends CustomPainter {
  _DiagramPainter(this.figure, this.now);
  final String figure;
  final double now;

  static const period = 4.0;
  static const _pxPerSecShare = 0.32; // of the height per second

  static double stillTime(String fig) => switch (fig) {
    'B' => 0.8,
    'C' => 0.28,
    'D' => 2.0,
    _ => 0.4,
  };

  static const _a = [_M(0.0, 0.8, Frosting.pink), _M(1.4, 2.2, Frosting.mint), _M(2.8, 3.4, Frosting.pink)];
  static const _b = [_M(0.2, 1.4, Frosting.cream), _M(2.0, 2.6, Frosting.pink), _M(3.0, 3.6, Frosting.cream)];
  static const _cc = [
    _M(0.2, 0.36, Frosting.pink, dot: true),
    _M(0.8, 0.96, Frosting.mint, dot: true),
    _M(1.4, 1.56, Frosting.pink, dot: true),
    _M(2.2, 3.0, Frosting.mint),
    _M(3.5, 3.66, Frosting.pink, dot: true),
  ];
  static const _d = [_M(0.0, 0.8, Frosting.pink), _M(1.6, 2.4, Frosting.pink), _M(2.8, 3.6, Frosting.mint)];
  static const _bell = 1.2;

  List<_M> get _marks => switch (figure) {
    'B' => _b,
    'C' => _cc,
    'D' => _d,
    _ => _a,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final pps = size.height * _pxPerSecShare;
    final lineY = size.height * 0.70;
    final strip = Rect.fromLTRB(size.width * 0.22, 0, size.width * 0.78, lineY + 6);
    double y(double t) => lineY - (t - now) * pps;

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(strip, const Radius.circular(6)));
    canvas.drawRect(strip, Paint()..color = Palette.sponge);
    for (final k in const [-1, 0, 1]) {
      final shift = k * period;
      for (final m in _marks) {
        final top = y(m.t1 + shift), bottom = y(m.t0 + shift);
        if (bottom < 0 || top > strip.bottom) continue;
        final inset = m.dot ? strip.width * 0.3 : 4.0;
        paintFrostingFill(
          canvas,
          Rect.fromLTRB(strip.left + inset, top, strip.right - inset, bottom),
          m.f,
          radius: m.dot ? 8 : 4,
        );
      }
      if (figure == 'D') {
        final by = y(_bell + shift);
        if (by > 0 && by < strip.bottom) {
          paintDottedPath(
            canvas,
            Path()
              ..moveTo(strip.left, by)
              ..lineTo(strip.right, by),
            dot: 2,
            gap: 3,
          );
          final c = Offset(strip.center.dx, by - 2);
          canvas.drawArc(Rect.fromCircle(center: c, radius: 6), math.pi, math.pi, true, Paint()..color = Palette.gold);
          canvas.drawArc(
            Rect.fromCircle(center: c, radius: 6),
            math.pi,
            math.pi,
            true,
            Paint()
              ..color = Palette.ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2,
          );
        }
      }
    }
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(strip, const Radius.circular(6)),
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // The piping line.
    canvas.drawLine(
      Offset(0, lineY),
      Offset(size.width, lineY),
      Paint()
        ..color = Palette.ink
        ..strokeWidth = 2,
    );

    // Which frosting is under the line.
    final local = now % period;
    _M? under;
    for (final m in _marks) {
      if (local >= m.t0 && local <= m.t1) under = m;
    }
    final r = math.min(size.width * 0.16, (size.height - lineY) * 0.32);
    final cy = size.height - r - 2;
    final leftC = Offset(r + 2, cy), rightC = Offset(size.width - r - 2, cy);
    // Fig. D: the two bags arc past each other and land exactly on the bell,
    // the moment the colours swap (as in the piping screen); they cross back
    // before the loop restarts. Other figures never swap.
    final p = figure == 'D' ? _swapProgress(local) : 0.0;
    final lift = math.sin(p * math.pi) * r * 0.9;
    final pinkC = Offset.lerp(leftC, rightC, p)!.translate(0, -lift);
    final mintC = Offset.lerp(rightC, leftC, p)!.translate(0, lift * 0.35);
    final cream = under?.f == Frosting.cream;
    _thumb(canvas, mintC, r, Frosting.mint, under != null && (cream || under.f == Frosting.mint), cream);
    _thumb(canvas, pinkC, r, Frosting.pink, under != null && (cream || under.f == Frosting.pink), cream);
  }

  static const _swapIn = 0.6, _backStart = 3.65;

  /// 0 = pink bag on the left, 1 = pink bag on the right (Fig. D only).
  static double _swapProgress(double local) {
    const ease = Curves.easeInOutCubic;
    if (local < _bell - _swapIn) return 0;
    if (local < _bell) return ease.transform((local - (_bell - _swapIn)) / _swapIn);
    if (local < _backStart) return 1;
    return 1 - ease.transform(((local - _backStart) / (period - _backStart)).clamp(0.0, 1.0));
  }

  void _thumb(Canvas canvas, Offset c, double r, Frosting bag, bool on, bool cream) {
    // A pressed thumb squashes like the bag it squeezes (scaleX 1.04, scaleY 0.92).
    final rect = on
        ? Rect.fromCenter(center: c.translate(0, r * 0.08), width: r * 2 * 1.04, height: r * 2 * 0.92)
        : Rect.fromCircle(center: c, radius: r);
    if (on) {
      paintFrostingFill(canvas, rect, cream ? Frosting.cream : bag, radius: r);
    } else {
      canvas.drawOval(rect, Paint()..color = Palette.paper);
      paintDottedPath(canvas, Path()..addOval(rect), color: frostingDeep(bag), dot: 2, gap: 3);
    }
  }

  @override
  bool shouldRepaint(_DiagramPainter old) => old.now != now || old.figure != figure;
}
