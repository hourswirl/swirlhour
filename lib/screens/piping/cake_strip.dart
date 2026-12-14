import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../engine/model.dart';
import '../../engine/rules.dart';
import '../../game/strip_source.dart';
import '../../theme/palette.dart';
import '../../widgets/dotted.dart';
import '../../widgets/frosting_painter.dart';
import '../../widgets/icon_img.dart';

/// Decoded art for painters (`assets/art/<name>.png`). [get] starts loading
/// on first use and returns null until the image is ready; [loaded] ticks
/// when one arrives so painters repaint. Missing files stay null (painters
/// draw a fallback).
abstract final class ArtCache {
  static final Map<String, ui.Image> _images = {};
  static final Set<String> _asked = {};
  static final ValueNotifier<int> loaded = ValueNotifier(0);

  static ui.Image? get(String name) {
    final img = _images[name];
    if (img != null) return img;
    if (_asked.add(name)) {
      final stream = AssetImage('assets/art/$name.png').resolve(ImageConfiguration.empty);
      stream.addListener(
        ImageStreamListener((info, _) {
          _images[name] = info.image;
          loaded.value++;
        }, onError: (_, _) {}),
      );
    }
    return null;
  }
}

/// The scrolling cake (GDD §6.5): a tall sponge on a turntable, side-on,
/// moving down past the piping line at [lineShare] of the height. Above the
/// line the dotted guides show what is coming; below it, what was piped,
/// drawn with [tip]. Time maps to height by the §2.5 integral.
class CakeStripPainter extends CustomPainter {
  CakeStripPainter({
    required this.source,
    required this.tip,
    this.dpPerSecond = Rules.scrollDpPerSecond,
    this.lineShare = 0.72,
    this.margin = 24,
    this.calm = false,
  }) : super(repaint: Listenable.merge([source, ArtCache.loaded]));

  final StripSource source;
  final String tip;
  final double dpPerSecond;
  final double lineShare;
  final double margin;
  final bool calm;

  @override
  void paint(Canvas canvas, Size size) {
    final cake = source.stripCake;
    final now = source.stripTime;
    final lineY = size.height * lineShare;
    final yNow = cakeHeightAt(cake, now, dpPerSecond: dpPerSecond);
    double ys(double t) => lineY - (cakeHeightAt(cake, t, dpPerSecond: dpPerSecond) - yNow);
    final left = margin, right = size.width - margin;
    final slump = source.stripSlump;

    canvas.save();
    if (slump > 0 && !calm) {
      // Two soft swings, then the cake sinks 30% and widens (900 ms).
      final anchor = Offset(size.width / 2, math.min(ys(0), size.height));
      final swing = slump < 0.6 ? 0.045 * math.sin(slump / 0.6 * 4 * math.pi) * (1 - slump / 0.6) : 0.0;
      final s = Curves.easeInCubic.transform(((slump - 0.35) / 0.65).clamp(0.0, 1.0));
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(swing);
      canvas.scale(1 + 0.15 * s, 1 - 0.3 * s);
      canvas.translate(-anchor.dx, -anchor.dy);
    }

    // ---- sponge body
    final top = ys(cake.endTime + 0.35);
    final bottom = ys(0);
    final body = Rect.fromLTRB(left, math.max(top, -60), right, math.min(bottom, size.height + 60));
    if (body.height > 0) {
      final cap = top > -60 ? const Radius.circular(22) : Radius.zero;
      final rr = RRect.fromRectAndCorners(body, topLeft: cap, topRight: cap);
      final tile = ArtCache.get('sponge_tile');
      final fill = Paint()..color = Palette.sponge;
      if (tile != null) {
        final m = Matrix4.identity()
          ..translateByDouble(left, lineY + yNow, 0, 1)
          ..scaleByDouble(0.5, 0.5, 1, 1);
        fill.shader = ImageShader(
          tile,
          TileMode.repeated,
          TileMode.repeated,
          m.storage,
          filterQuality: FilterQuality.low,
        );
      }
      canvas.drawRRect(rr, fill);
      // Sponge layers every 120 dp of cake, travelling with it.
      final layer = Paint()
        ..color = Palette.board.withValues(alpha: 0.16)
        ..strokeWidth = 2;
      const step = 120.0;
      final firstK = ((yNow - (size.height - lineY)) / step).floor();
      for (var k = math.max(1, firstK); k < firstK + size.height / step + 3; k++) {
        final y = lineY - (k * step - yNow);
        if (y < body.top + 10 || y > body.bottom - 4) continue;
        canvas.drawLine(Offset(left + 2, y), Offset(right - 2, y), layer);
      }
      final ink = Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawRRect(rr, ink);

      canvas.save();
      canvas.clipRRect(rr);
      // ---- guides
      for (final m in cake.marks) {
        final y0 = ys(m.t1), y1 = ys(m.t0);
        if (y1 < -20 || y0 > size.height + 20) continue;
        paintMarkGuide(canvas, Rect.fromLTRB(left + 14, y0, right - 14, y1), m);
      }
      // ---- what was piped (below the line)
      for (final r in source.stripPiped) {
        final y0 = ys(r.t1), y1 = ys(r.t0);
        if (y0 > size.height + 20) continue;
        if (y1 < -20) continue;
        paintPipedRun(canvas, Rect.fromLTRB(left + 20, y0, right - 20, y1), r.frosting, tip);
      }
      // ---- bells
      for (final b in cake.bells) {
        final y = ys(b);
        if (y < -20 || y > size.height + 20) continue;
        paintBellMarker(canvas, y, left + 4, right - 4, size: 22);
      }
      canvas.restore();
    }

    // ---- turntable under the cake
    if (bottom < size.height + 80) {
      final tt = ArtCache.get('turntable');
      final w = (right - left) * 1.18;
      final h = w * 180 / 900;
      final dst = Rect.fromLTWH(size.width / 2 - w / 2, bottom - h * 46 / 180, w, h);
      if (tt != null) {
        canvas.drawImageRect(
          tt,
          const Rect.fromLTWH(0, 0, 900, 180),
          dst,
          Paint()..filterQuality = FilterQuality.medium,
        );
      } else {
        final plate = RRect.fromRectAndRadius(
          Rect.fromLTWH(dst.left, bottom - 4, dst.width, 14),
          const Radius.circular(7),
        );
        canvas.drawRRect(plate, Paint()..color = Palette.board);
        canvas.drawRRect(
          plate,
          Paint()
            ..color = Palette.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    canvas.restore();

    // ---- the piping line
    paintDottedPath(
      canvas,
      Path()
        ..moveTo(6, lineY)
        ..lineTo(size.width - 6, lineY),
      color: Palette.ink,
      dot: 3.2,
      gap: 4.5,
    );
  }

  @override
  bool shouldRepaint(CakeStripPainter old) =>
      old.source != source ||
      old.tip != tip ||
      old.dpPerSecond != dpPerSecond ||
      old.lineShare != lineShare ||
      old.calm != calm;
}

/// The two piping bags at the line (art `bag_left.png` = the pink bag,
/// `bag_right.png` = the mint bag; the frosting is drawn behind the bag's
/// window). [swap] 0..1 moves them across (bells). A held bag squeezes
/// (scaleY 0.92 / scaleX 1.04) unless [calm]; cream squeezes both and adds
/// a swirl in the middle of the line.
class PipingBags extends StatelessWidget {
  const PipingBags({
    super.key,
    required this.width,
    required this.lineY,
    required this.swap,
    required this.piping,
    required this.calm,
    this.bagWidth = 60,
  });

  final double width;
  final double lineY;
  final double swap;

  /// The frosting being piped now (none = no bag squeezes).
  final Frosting piping;
  final bool calm;
  final double bagWidth;

  // bag_*.png is 260x420; the frosting window (x0, y0, x1, y1).
  static const _imgW = 260.0, _imgH = 420.0;
  static const _window = Rect.fromLTRB(62, 112, 198, 262);

  @override
  Widget build(BuildContext context) {
    final h = bagWidth * _imgH / _imgW;
    final lx = width * 0.27, rx = width * 0.73;
    final arc = math.sin(swap * math.pi);
    final pinkX = lx + (rx - lx) * swap;
    final mintX = rx + (lx - rx) * swap;
    final pinkHeld = piping == Frosting.pink || piping == Frosting.cream;
    final mintHeld = piping == Frosting.mint || piping == Frosting.cream;
    Widget bag(Frosting f, String art, double cx, double lift, bool held) {
      final scale = calm || !held ? Matrix4.identity() : Matrix4.diagonal3Values(1.04, 0.92, 1);
      return Positioned(
        left: cx - bagWidth / 2,
        top: lineY - h - lift,
        width: bagWidth,
        height: h,
        child: AnimatedContainer(
          duration: Duration(milliseconds: held ? 70 : 120),
          transform: scale,
          transformAlignment: Alignment.bottomCenter,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _BagWindowPainter(f, _window, _imgW, _imgH)),
              Image.asset(
                'assets/art/$art.png',
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => CustomPaint(painter: _BagFallbackPainter()),
              ),
            ],
          ),
        ),
      );
    }

    return IgnorePointer(
      child: Stack(
        children: [
          // The bag travelling over arcs above the other.
          bag(Frosting.mint, 'bag_right', mintX, -6 * arc, mintHeld),
          bag(Frosting.pink, 'bag_left', pinkX, 26 * arc, pinkHeld),
          if (piping != Frosting.none)
            Positioned(
              left: (piping == Frosting.cream ? width / 2 : (piping == Frosting.pink ? pinkX : mintX)) - 12,
              top: lineY - 12,
              width: 24,
              height: 24,
              child: CustomPaint(painter: _DollopPainter(piping)),
            ),
        ],
      ),
    );
  }
}

class _BagWindowPainter extends CustomPainter {
  _BagWindowPainter(this.f, this.window, this.w, this.h);
  final Frosting f;
  final Rect window;
  final double w, h;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / w, sy = size.height / h;
    final r = Rect.fromLTRB(window.left * sx, window.top * sy, window.right * sx, window.bottom * sy + 10 * sy);
    canvas.drawRect(r, Paint()..color = frostingColor(f));
    canvas.save();
    canvas.clipRect(r);
    paintFrostingPattern(canvas, r, f);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BagWindowPainter old) => old.f != f;
}

class _BagFallbackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Path()
      ..moveTo(w * 0.38, h * 0.12)
      ..quadraticBezierTo(w * 0.02, h * 0.3, w * 0.45, h * 0.86)
      ..lineTo(w * 0.5, h)
      ..lineTo(w * 0.55, h * 0.86)
      ..quadraticBezierTo(w * 0.98, h * 0.3, w * 0.62, h * 0.12)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_BagFallbackPainter old) => false;
}

class _DollopPainter extends CustomPainter {
  _DollopPainter(this.f);
  final Frosting f;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    final path = Path();
    for (var i = 0; i <= 48; i++) {
      final a = i / 48 * 2 * math.pi;
      final rr = r * (0.82 + 0.18 * math.cos(a * 5));
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = frostingColor(f));
    canvas.save();
    canvas.clipPath(path);
    paintFrostingPattern(canvas, Offset.zero & size, f);
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..color = frostingDeep(f)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(_DollopPainter old) => old.f != f;
}

/// Dotted thumb outlines over the two pads (GDD §6.5 pad hints), each
/// labelled with the frosting its pad pipes.
class PadHints extends StatelessWidget {
  const PadHints({
    super.key,
    required this.visible,
    required this.leftColour,
    required this.rightColour,
    this.zoneShare = 0.42,
    this.highlight,
  });
  final bool visible;
  final Frosting leftColour, rightColour;
  final double zoneShare;

  /// Pads to emphasise (coach): (left, right), or null.
  final (bool, bool)? highlight;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: LayoutBuilder(
        builder: (context, c) {
          final zoneTop = c.maxHeight * (1 - zoneShare);
          final cy = zoneTop + c.maxHeight * zoneShare * 0.62;
          Widget hint(double cx, Frosting f, bool on, String side) {
            final colour = frostingDeep(f);
            return Positioned(
              left: cx - 40,
              top: cy - 40,
              width: 80,
              height: 80,
              child: Semantics(
                label: '$side thumb, ${f.name}',
                child: Opacity(
                  opacity: on ? 1 : 0.75,
                  child: DottedBox(
                    radius: 40,
                    color: colour,
                    child: Center(child: IconImg('thumb', size: 40, color: colour)),
                  ),
                ),
              ),
            );
          }

          final hl = highlight;
          return Stack(
            children: [
              if (hl == null || hl.$1) hint(c.maxWidth * 0.25, leftColour, hl?.$1 ?? false, 'Left'),
              if (hl == null || hl.$2) hint(c.maxWidth * 0.75, rightColour, hl?.$2 ?? false, 'Right'),
            ],
          );
        },
      ),
    ),
  );
}
