import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/dotted.dart';
import '../../widgets/icon_img.dart';
import 'meta_page.dart';

/// The Back Room pegboard: one paperDeep board with a grid of peg holes.
class Pegboard extends StatelessWidget {
  const Pegboard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PegboardPainter(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

class _PegboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    canvas.drawRRect(r, Paint()..color = Palette.paperDeep);
    final hole = Paint()..color = Palette.inkSoft.withValues(alpha: 0.22);
    const pitch = 24.0;
    for (double y = pitch / 2; y < size.height; y += pitch) {
      for (double x = pitch / 2; x < size.width; x += pitch) {
        canvas.drawCircle(Offset(x, y), 2.2, hole);
      }
    }
    canvas.drawRRect(
      r.deflate(0.75),
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_PegboardPainter old) => false;
}

/// One toggle on the pegboard: icon, name, and a hanging tag that flips
/// between "ON" (mint, dots) and "OFF" (paper, dotted outline) with a
/// small swing. The whole row is the tap target.
class TagToggle extends StatelessWidget {
  const TagToggle({super.key, required this.icon, required this.label, required this.value, required this.onChanged});
  final String icon;
  final String label;
  final bool value;

  /// Null shows the tag but ignores taps (Calm motion forced by the system).
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final calm = calmMotion(context);
    final enabled = onChanged != null;
    return Semantics(
      container: true,
      label: label,
      toggled: value,
      enabled: enabled,
      excludeSemantics: true,
      onTap: enabled ? () => onChanged!(!value) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                metaTap();
                onChanged!(!value);
              }
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            children: [
              IconImg(icon, size: 28, color: enabled ? Palette.ink : Palette.inkSoft),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  style: TypeScale.heading.copyWith(color: enabled ? Palette.ink : Palette.inkSoft),
                ),
              ),
              const SizedBox(width: 8),
              _SwingingTag(on: value, calm: calm),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwingingTag extends StatefulWidget {
  const _SwingingTag({required this.on, required this.calm});
  final bool on;
  final bool calm;

  @override
  State<_SwingingTag> createState() => _SwingingTagState();
}

class _SwingingTagState extends State<_SwingingTag> with SingleTickerProviderStateMixin {
  // Runs 0 -> 1 once per flip: two damped swings from the peg in 800 ms,
  // at a steady pendulum rate (each swing ~400 ms), settling to rest.
  late final AnimationController _swing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
    value: 1,
  );

  @override
  void didUpdateWidget(_SwingingTag old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on && !widget.calm) _swing.forward(from: 0);
  }

  @override
  void dispose() {
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = SizedBox(
      width: 76,
      height: 60,
      child: CustomPaint(
        painter: _TagPainter(on: widget.on),
        child: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Center(
            child: Text(widget.on ? 'ON' : 'OFF', style: TypeScale.button.copyWith(fontSize: 17, color: Palette.ink)),
          ),
        ),
      ),
    );
    if (widget.calm) return tag;
    return AnimatedBuilder(
      animation: _swing,
      builder: (_, child) {
        final u = _swing.value;
        // The flip kicks the tag one way (ON swings right, OFF left).
        final dir = widget.on ? 1.0 : -1.0;
        return Transform.rotate(
          alignment: Alignment.topCenter,
          angle: dir * 0.16 * math.exp(-3.5 * u) * math.sin(u * math.pi * 4) * (1 - u),
          child: child,
        );
      },
      child: tag,
    );
  }
}

class _TagPainter extends CustomPainter {
  _TagPainter({required this.on});
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final peg = Offset(size.width / 2, 4);
    final ink = Paint()
      ..color = Palette.ink
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 16, size.width - 4, size.height - 18),
      const Radius.circular(8),
    );
    // string from the peg to the tag's hole
    canvas.drawLine(peg, Offset(size.width / 2 - 10, body.top + 6), ink);
    canvas.drawLine(peg, Offset(size.width / 2 + 10, body.top + 6), ink);
    canvas.drawCircle(peg, 3.5, Paint()..color = Palette.board);
    canvas.drawCircle(peg, 3.5, ink);
    if (on) {
      canvas.drawRRect(body, Paint()..color = Palette.mint);
      canvas.save();
      canvas.clipRRect(body);
      final dot = Paint()..color = Palette.mintDeep;
      for (double y = body.top + 4; y < body.bottom; y += 7) {
        for (double x = body.left + 4 + ((y ~/ 7).isOdd ? 3.5 : 0); x < body.right; x += 7) {
          canvas.drawCircle(Offset(x, y), 1.1, dot);
        }
      }
      canvas.restore();
      canvas.drawRRect(body, ink);
    } else {
      canvas.drawRRect(body, Paint()..color = Palette.paper);
      paintDottedPath(canvas, Path()..addRRect(body), color: Palette.ink, dot: 2, gap: 4);
    }
    // the tag's punched hole
    final hole = Offset(size.width / 2, body.top + 6);
    canvas.drawCircle(hole, 3, Paint()..color = Palette.paperDeep);
    canvas.drawCircle(hole, 3, ink);
  }

  @override
  bool shouldRepaint(_TagPainter old) => old.on != on;
}

/// A link on the pegboard (Piping Lessons, Privacy Note, Wipe the Counter).
class PegLink extends StatelessWidget {
  const PegLink({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = Palette.ink,
  });
  final String icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        metaTap();
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(
          children: [
            IconImg(icon, size: 28, color: iconColor),
            const SizedBox(width: 12),
            Expanded(child: Text(label, maxLines: 2, style: TypeScale.heading)),
            Transform.flip(flipX: true, child: const IconImg('back', size: 24, color: Palette.ink)),
            const SizedBox(width: 8),
          ],
        ),
      ),
    ),
  );
}
