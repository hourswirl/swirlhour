import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'icon_img.dart';

/// Primary action: cherry fill, cream label, piped-edge outline.
class CherryButton extends StatelessWidget {
  const CherryButton({super.key, required this.label, required this.onPressed, this.icon, this.expand = false});
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) => PipedButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        expand: expand,
        fill: Palette.cherry,
        textColor: Palette.cream,
      );
}

/// Secondary action: paper fill, ink label, piped-edge outline.
class InkButton extends StatelessWidget {
  const InkButton({super.key, required this.label, required this.onPressed, this.icon, this.expand = false, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool expand;

  /// Uses caramel for destructive actions (Wipe It).
  final bool danger;

  @override
  Widget build(BuildContext context) => PipedButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        expand: expand,
        fill: danger ? Palette.caramel : Palette.paper,
        textColor: danger ? Palette.cream : Palette.ink,
      );
}

/// Shared button body: squash on press, overshoot on release.
class PipedButton extends StatefulWidget {
  const PipedButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.fill,
    required this.textColor,
    this.icon,
    this.expand = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final Color fill;
  final Color textColor;
  final String? icon;
  final bool expand;

  @override
  State<PipedButton> createState() => _PipedButtonState();
}

class _PipedButtonState extends State<PipedButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final calm = calmMotion(context);
    final fill = enabled ? widget.fill : Palette.paperDeep;
    final text = enabled ? widget.textColor : Palette.inkSoft;
    final scale = calm ? 1.0 : (_down ? 0.96 : 1.0);
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[IconImg(widget.icon!, size: 24, color: text), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            widget.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TypeScale.button.copyWith(color: text),
          ),
        ),
      ],
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                Audio.instance.play(Sfx.uiTap);
                Haptics.tap();
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: scale,
          duration: _down ? Motion.press : Motion.release,
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 120),
            child: CustomPaint(
              painter: _PipedEdgePainter(fill: fill, dotted: !enabled, shadow: enabled && !_down),
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), child: Center(widthFactor: 1, child: content)),
            ),
          ),
        ),
      ),
    );
  }
}

class _PipedEdgePainter extends CustomPainter {
  _PipedEdgePainter({required this.fill, required this.dotted, required this.shadow});
  final Color fill;
  final bool dotted;
  final bool shadow;

  Path _wavy(Rect r, double radius) {
    // A rounded rect whose straight edges wobble by 1 dp, like piped icing.
    final base = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));
    final out = Path();
    for (final m in base.computeMetrics()) {
      const step = 4.0;
      for (double d = 0; d <= m.length; d += step) {
        final t = m.getTangentForOffset(d)!;
        final n = Offset(-t.vector.dy, t.vector.dx);
        final p = t.position + n * math.sin(d / 9) * 1.0;
        d == 0 ? out.moveTo(p.dx, p.dy) : out.lineTo(p.dx, p.dy);
      }
      out.close();
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(2);
    final path = _wavy(r, 16);
    if (shadow) {
      canvas.drawPath(
          path.shift(const Offset(0, 3)),
          Paint()
            ..color = Palette.ink.withValues(alpha: 0.18)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    }
    canvas.drawPath(path, Paint()..color = fill);
    if (dotted) {
      final p = Paint()..color = Palette.inkSoft;
      for (final m in path.computeMetrics()) {
        for (double d = 0; d < m.length; d += 8) {
          canvas.drawCircle(m.getTangentForOffset(d)!.position, 1.2, p);
        }
      }
    } else {
      canvas.drawPath(
          path,
          Paint()
            ..color = Palette.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_PipedEdgePainter old) => old.fill != fill || old.dotted != dotted || old.shadow != shadow;
}

/// A round icon-only button (whisk, back arrow) with a ≥48 dp target.
class IconCircleButton extends StatelessWidget {
  const IconCircleButton({super.key, required this.icon, required this.label, required this.onPressed, this.size = 48});
  final String icon;
  final String label;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Audio.instance.play(Sfx.uiTap);
            Haptics.tap();
            onPressed();
          },
          child: SizedBox(
            width: math.max(48, size),
            height: math.max(48, size),
            child: Center(child: IconImg(icon, size: size * 0.6, color: Palette.ink)),
          ),
        ),
      );
}

/// Back arrow used in every screen header.
class BackArrow extends StatelessWidget {
  const BackArrow({super.key, this.onPressed});
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) =>
      IconCircleButton(icon: 'back', label: 'Back', onPressed: onPressed ?? () => Navigator.of(context).maybePop());
}
