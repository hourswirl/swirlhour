import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../routes.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/dotted.dart';

/// Splash (GDD §6.1): a nozzle pipes the "Swirl Hour" logotype along a
/// dotted guide, "Fig. 1" fades in, then the Shop Front. Tapping skips.
/// Calm motion: the logo simply fades in.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 1600);
  late final AnimationController _c = AnimationController(vsync: this, duration: _total)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _leave();
    });
  bool _started = false;
  bool _left = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      // Warm the images the splash and the hub show first (matters on web).
      for (final a in const ['logo', 'paper_bg', 'nozzle_round', 'shop_facade', 'awning_pink', 'chalkboard']) {
        precacheImage(AssetImage('assets/art/$a.png'), context, onError: (_, _) {});
      }
      _c.forward();
    }
  }

  void _leave() {
    if (_left || !mounted) return;
    // Only the splash on top leaves.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _left = true;
    Navigator.of(context).pushReplacementNamed(Routes.shop);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calm = calmMotion(context);
    return Scaffold(
      backgroundColor: Palette.paper,
      body: Semantics(
        button: true,
        label: 'Swirl Hour. Tap to skip',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _leave,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/art/paper_bg.png', fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox()),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, k) {
                    // logo.png is 1000x860: the emblem with the name under it.
                    final logoW = math.min(math.min(k.maxWidth - 48, 340.0), (k.maxHeight - 96) * 1000 / 860);
                    final logoH = logoW * 860 / 1000;
                    return Center(
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, _) {
                          final t = _c.value;
                          // 0..0.7 piping the logo, 0.7..0.9 caption fades in.
                          final draw = Curves.easeInOutCubic.transform((t / 0.7).clamp(0.0, 1.0));
                          final caption = ((t - 0.65) / 0.25).clamp(0.0, 1.0);
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: logoW,
                                height: logoH,
                                child: calm
                                    ? Opacity(opacity: draw, child: _logo())
                                    : _PipedLogo(progress: draw, logo: _logo()),
                              ),
                              const SizedBox(height: 16),
                              Opacity(
                                opacity: caption,
                                child: Text('Fig. 1', style: TypeScale.caption.copyWith(fontSize: 16)),
                              ),
                            ],
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logo() => Image.asset(
    'assets/art/logo.png',
    fit: BoxFit.contain,
    semanticLabel: 'Swirl Hour',
    errorBuilder: (_, _, _) => const Center(child: Text('Swirl Hour', style: TypeScale.display)),
  );
}

/// The logo revealed behind a moving nozzle that pipes along a looping
/// cursive path (a trochoid: small loops like joined-up lettering), over a
/// dotted guide of its outline box. At the end the nozzle lifts away.
class _PipedLogo extends StatelessWidget {
  const _PipedLogo({required this.progress, required this.logo});
  final double progress;
  final Widget logo;

  static const _loops = 5;
  static const _nozzle = 34.0;

  /// The nozzle tip at [p] (0..1) in a [w] x [h] box, and its heading.
  static (Offset, double) pathAt(double p, double w, double h) {
    final u = p * _loops * 2 * math.pi;
    final r = w * 0.034;
    final x = w * (0.05 + 0.9 * p) - r * math.sin(u);
    // Along the name, which sits in the bottom part of the logo.
    final y = h * 0.80 - r * 1.5 * math.cos(u) + h * 0.03 * math.sin(p * math.pi);
    final dx = w * 0.9 / (_loops * 2 * math.pi) - r * math.cos(u);
    final dy = r * 1.5 * math.sin(u);
    return (Offset(x, y), math.atan2(dy, dx));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, k) {
      final w = k.maxWidth, h = k.maxHeight;
      final (tip, heading) = pathAt(progress, w, h);
      // The reveal edge stays just ahead of the loops.
      final reveal = progress >= 1 ? 1.0 : ((w * (0.05 + 0.9 * progress) + w * 0.034) / w).clamp(0.0, 1.0);
      final lift = ((progress - 0.92) / 0.08).clamp(0.0, 1.0);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 1 - progress,
              child: CustomPaint(painter: _GuidePainter()),
            ),
          ),
          Positioned.fill(
            child: ClipRect(clipper: _Reveal(reveal), child: logo),
          ),
          if (progress > 0 && progress < 1)
            Positioned(
              left: tip.dx - _nozzle / 2,
              top: tip.dy - _nozzle - lift * 24,
              child: Opacity(
                opacity: 1 - lift,
                child: Transform.rotate(
                  alignment: Alignment.bottomCenter,
                  // Lean a little into the stroke, like a hand pulling the bag.
                  angle: heading.clamp(-1.2, 1.2) * 0.25,
                  child: Image.asset(
                    'assets/art/nozzle_round.png',
                    width: _nozzle,
                    height: _nozzle,
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Reveal extends CustomClipper<Rect> {
  _Reveal(this.progress);
  final double progress;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * progress, size.height);
  @override
  bool shouldReclip(_Reveal old) => old.progress != progress;
}

class _GuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius((Offset.zero & size).deflate(6), const Radius.circular(40));
    paintDottedPath(canvas, Path()..addRRect(r), color: Palette.inkSoft);
  }

  @override
  bool shouldRepaint(_GuidePainter old) => false;
}
