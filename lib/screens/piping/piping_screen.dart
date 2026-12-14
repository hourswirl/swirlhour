import 'package:flutter/material.dart';

import '../../data/pantry_catalog.dart';
import '../../data/store_scope.dart';
import '../../engine/model.dart';
import '../../game/run_controller.dart';
import '../../routes.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../widgets/thumb_pads.dart';
import 'cake_strip.dart';
import 'hud.dart';
import 'whisk_break.dart';

/// Share of the screen height where the piping line sits.
const double pipingLineShare = 0.72;

/// Share of the screen height (from the bottom) taken by the thumb pads.
const double padZoneShare = 0.42;

/// The gameplay screen (GDD §6.5) for an order, Today's Special or Lunch
/// Rush. One [RunController] (one Ticker) drives the cake; the screen
/// draws it and navigates when the controller reports the outcome.
class PipingScreen extends StatefulWidget {
  const PipingScreen({super.key, required this.args, this.rushSeed});
  final PipeArgs args;

  /// Tests fix the Lunch Rush seed; null = the start time.
  final int? rushSeed;

  @override
  State<PipingScreen> createState() => PipingScreenState();
}

class PipingScreenState extends State<PipingScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final RunController controller;
  final _pads = GlobalKey<ThumbPadsState>();
  final _break = GlobalKey<WhiskBreakOverlayState>();
  bool _paused = false;
  bool _inCountdown = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    final store = StoreScope.read(context);
    controller = RunController(widget.args, store, this, onOutcome: _go, rushSeed: widget.rushSeed);
    controller.addListener(_watch);
    WidgetsBinding.instance.addObserver(this);
    controller.start();
  }

  /// Rebuild the screen only when the pause state changes.
  void _watch() {
    final p = controller.paused;
    final cd = controller.countdownLeft != null;
    final done = controller.phase == RunPhase.done;
    if (p != _paused || cd != _inCountdown || done != _done) {
      setState(() {
        _paused = p;
        _inCountdown = cd;
        _done = done;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      openWhiskBreak();
    }
  }

  /// Whisk Break: freeze everything and clear the pads.
  void openWhiskBreak() {
    if (controller.phase == RunPhase.done) return;
    controller.pause();
    _pads.currentState?.clear();
  }

  void _go(RunOutcome o) {
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (o.clearStack) {
      nav.pushNamedAndRemoveUntil(o.route, (_) => false, arguments: o.args);
    } else {
      nav.pushReplacementNamed(o.route, arguments: o.args);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_watch);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final calm = calmMotion(context);
    final store = StoreScope.of(context);
    final tip = store.equipped(PantryCategory.tips);
    final sprinkles = store.equipped(PantryCategory.sprinkles);
    final c = controller;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_paused && !_inCountdown) {
          _break.currentState?.back();
        } else {
          openWhiskBreak();
        }
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            final lineY = h * pipingLineShare;
            final top = MediaQuery.paddingOf(context).top;
            return ThumbPads(
              key: _pads,
              enabled: !_paused && !_done,
              zoneShare: padZoneShare,
              onChanged: c.setPads,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Semantics(
                      label: '${c.title}, cake',
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: CakeStripPainter(source: c, tip: tip, lineShare: pipingLineShare, calm: calm),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: ListenableBuilder(
                      listenable: c,
                      builder: (context, _) => PipingBags(
                        width: w,
                        lineY: lineY,
                        swap: bagSwapAt(c.cake, c.displayTime, calm: calm),
                        piping: c.phase == RunPhase.running && c.coach == null && !c.paused
                            ? c.run.currentFrosting
                            : Frosting.none,
                        calm: calm,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: ListenableBuilder(
                      listenable: c,
                      builder: (context, _) {
                        final coach = c.coach;
                        (bool, bool)? hl;
                        if (coach != null && coach.need != CoachNeed.lift) {
                          final want = coach.need == CoachNeed.pink ? Frosting.pink : Frosting.mint;
                          final leftPipes = c.run.leftColour == want;
                          hl = (leftPipes, !leftPipes);
                        }
                        return PadHints(
                          visible: c.showPadHints || hl != null,
                          leftColour: c.run.leftColour,
                          rightColour: c.run.rightColour,
                          zoneShare: padZoneShare,
                          highlight: hl,
                        );
                      },
                    ),
                  ),
                  if (calm)
                    Positioned.fill(
                      child: ListenableBuilder(
                        listenable: c,
                        builder: (context, _) {
                          if (c.slumpProgress <= 0) return const SizedBox.shrink();
                          // Calm motion: a 300 ms fade to the slumped cake.
                          final o = (c.slumpProgress * 3).clamp(0.0, 1.0);
                          return IgnorePointer(
                            child: Opacity(
                              opacity: o,
                              child: Align(
                                alignment: const Alignment(0, 0.25),
                                child: Image.asset(
                                  'assets/art/slumped_cake.png',
                                  width: w * 0.8,
                                  excludeFromSemantics: true,
                                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  Positioned.fill(
                    child: GradePops(c: c, lineY: lineY, width: w, calm: calm, sprinkles: sprinkles),
                  ),
                  Positioned.fill(
                    child: SugarRushFrame(c: c, calm: calm, sprinkles: sprinkles, bannerTop: top + 112),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ColoredBox(
                          color: Palette.paper,
                          child: SizedBox(height: top, width: double.infinity),
                        ),
                        HudBar(c: c, onWhisk: openWhiskBreak, calm: calm),
                        FlowRow(c: c, calm: calm),
                      ],
                    ),
                  ),
                  if (c.rush != null)
                    Positioned(
                      top: top + 64,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: TimeAddedFloat(c: c, calm: calm),
                      ),
                    ),
                  Positioned(
                    left: 32,
                    right: 32,
                    top: h * 0.3,
                    child: ListenableBuilder(
                      listenable: c,
                      builder: (context, _) {
                        final coach = c.coach;
                        if (coach == null || c.paused) return const SizedBox.shrink();
                        return Center(child: CoachCard(line: coach.line));
                      },
                    ),
                  ),
                  if (_paused && !_inCountdown && !_done)
                    Positioned.fill(
                      child: WhiskBreakOverlay(
                        key: _break,
                        rush: c.rush != null,
                        onCarryOn: () => c.carryOn(calm: calm),
                        onStartOver: c.startOver,
                        onLeave: c.leave,
                      ),
                    ),
                  if (_inCountdown)
                    Positioned.fill(
                      child: ListenableBuilder(
                        listenable: c,
                        builder: (context, _) {
                          final left = c.countdownLeft ?? 0;
                          return ResumeCountdown(digit: c.countdownDigit, phase: left.ceil() - left, calm: calm);
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
