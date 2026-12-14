import 'package:flutter/widgets.dart';

import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';
import '../../widgets/plate.dart';

/// The Whisk Break card over a dimmed cake (GDD §6.6): Carry On, Start Over
/// (not in Lunch Rush), Back to the Shop. In an order or Today's Special,
/// Back to the Shop first asks "Leave this cake? It won't count.".
class WhiskBreakOverlay extends StatefulWidget {
  const WhiskBreakOverlay({
    super.key,
    required this.rush,
    required this.onCarryOn,
    required this.onStartOver,
    required this.onLeave,
  });

  final bool rush;
  final VoidCallback onCarryOn;
  final VoidCallback onStartOver;
  final VoidCallback onLeave;

  @override
  State<WhiskBreakOverlay> createState() => WhiskBreakOverlayState();
}

class WhiskBreakOverlayState extends State<WhiskBreakOverlay> {
  bool _confirm = false;

  /// System back while the card is open: closes the leave question, or
  /// carries on.
  void back() {
    if (_confirm) {
      setState(() => _confirm = false);
    } else {
      widget.onCarryOn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = _confirm
        ? Plate(
            key: const ValueKey('confirm'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text("Leave this cake? It won't count.", style: TypeScale.heading, maxLines: 3),
                const SizedBox(height: 16),
                CherryButton(label: 'Stay', onPressed: () => setState(() => _confirm = false), expand: true),
                const SizedBox(height: 12),
                InkButton(label: 'Leave', onPressed: widget.onLeave, expand: true),
              ],
            ),
          )
        : Plate(
            key: const ValueKey('break'),
            title: 'Whisk Break',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                CherryButton(label: 'Carry On', onPressed: widget.onCarryOn, expand: true),
                if (!widget.rush) ...[
                  const SizedBox(height: 12),
                  InkButton(label: 'Start Over', onPressed: widget.onStartOver, expand: true),
                ],
                const SizedBox(height: 12),
                InkButton(
                  label: 'Back to the Shop',
                  onPressed: widget.rush ? widget.onLeave : () => setState(() => _confirm = true),
                  expand: true,
                ),
              ],
            ),
          );
    return ColoredBox(
      color: Palette.paper.withValues(alpha: 0.45),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 360), child: card),
          ),
        ),
      ),
    );
  }
}

/// The resume countdown: "3", "2", "1" piped in pink frosting over the
/// dimmed cake ([digit] 1..3), or a single "Ready" with calm motion
/// ([digit] 0).
class ResumeCountdown extends StatelessWidget {
  const ResumeCountdown({super.key, required this.digit, required this.phase, required this.calm});
  final int digit;

  /// 0..1 through the current digit's second (for the pop).
  final double phase;
  final bool calm;

  @override
  Widget build(BuildContext context) {
    final text = digit == 0 ? 'Ready' : '$digit';
    final size = digit == 0 ? 64.0 : 120.0;
    final scale = calm ? 1.0 : 0.85 + 0.15 * Curves.easeOutBack.transform((phase / 0.35).clamp(0.0, 1.0));
    final style = TypeScale.display.copyWith(fontSize: size, height: 1);
    return IgnorePointer(
      child: ColoredBox(
        color: Palette.paper.withValues(alpha: 0.45),
        child: Center(
          child: Semantics(
            liveRegion: true,
            label: text,
            excludeSemantics: true,
            child: Transform.scale(
              scale: scale,
              child: Stack(
                children: [
                  Text(
                    text,
                    style: style.copyWith(
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 8
                        ..strokeJoin = StrokeJoin.round
                        ..color = Palette.pinkDeep,
                    ),
                  ),
                  Text(text, style: style.copyWith(color: Palette.pink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first-cake coach line on a small plate.
class CoachCard extends StatelessWidget {
  const CoachCard({super.key, required this.line});
  final String line;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Semantics(
      liveRegion: true,
      child: Plate(
        tilt: -1,
        child: Text(line, style: TypeScale.heading, textAlign: TextAlign.center, maxLines: 2),
      ),
    ),
  );
}
