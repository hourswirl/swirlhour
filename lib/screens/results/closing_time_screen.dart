import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../audio/sfx.dart';
import '../../data/progress_store.dart';
import '../../routes.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';
import '../../widgets/plate.dart';
import '../flow/flow_util.dart';
import 'result_parts.dart';

/// One line of the Closing Time "Milestones" list.
class MilestoneLine {
  const MilestoneLine(this.cakes, this.tips);
  final int cakes;

  /// Tips paid now (first time), or null for a repeat ("reached").
  final int? tips;

  String get text => tips == null
      ? '${countOf(cakes, 'cake', 'cakes')} · reached'
      : '${countOf(cakes, 'cake', 'cakes')} · ${plusTips(tips!)}';
}

/// Every milestone reached this run: "+N tips" for one paid now (listed in
/// `report.milestones`, N from its TipLine), "reached" for the rest.
List<MilestoneLine> milestoneLines(ClosingArgs a) {
  final reached = {...a.report.milestonesReached, ...a.summary.milestones}.toList()..sort();
  return [
    for (final m in reached)
      MilestoneLine(
        m,
        a.report.milestones.contains(m)
            ? a.report.tipLines
                  .where((l) => l.source == TipSource.milestone && l.count == m)
                  .fold<int>(0, (s, l) => s + l.tips)
            : null,
      ),
  ];
}

/// Closing Time (GDD §6.9): the shop sign flips to CLOSED, cakes served
/// big, points, flow, Sugar Rushes, milestones and tips.
class ClosingTimeScreen extends StatefulWidget {
  const ClosingTimeScreen({super.key, required this.args});
  final ClosingArgs args;

  @override
  State<ClosingTimeScreen> createState() => _ClosingTimeScreenState();
}

class _ClosingTimeScreenState extends State<ClosingTimeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Audio.instance.music(null);
    Audio.instance.play(Sfx.closing);
    final rep = widget.args.report;
    if (calmMotion(context)) {
      _flip.value = 1;
      _cue(rep);
    } else {
      _flip.forward().whenComplete(() {
        if (mounted) _cue(rep);
      });
    }
  }

  void _cue(ResultReport rep) {
    if (widget.args.newBestCakes || widget.args.newBestPoints) Audio.instance.play(Sfx.newBest);
    if (rep.tipsEarned > 0) Audio.instance.play(Sfx.tips);
    if (rep.newRibbons.isNotEmpty) Audio.instance.play(Sfx.ribbon);
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  void _again() => Navigator.of(context).pushReplacementNamed(Routes.pipe, arguments: const PipeArgs.rush());

  @override
  Widget build(BuildContext context) {
    final a = widget.args;
    final s = a.summary;
    final lines = milestoneLines(a);
    // Milestone tips are listed under Milestones, so the tips block shows
    // only the other lines.
    final otherTips = a.report.tipLines.where((l) => l.source != TipSource.milestone).toList();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goShop(context);
      },
      child: Scaffold(
        backgroundColor: Palette.paper,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, k) {
                    final signH = math.min(120.0, k.maxHeight * 0.2);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: signH,
                            child: RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _flip,
                                builder: (_, _) => _FlipSign(t: _flip.value, height: signH),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            header: true,
                            child: Text('Closing Time', textAlign: TextAlign.center, style: TypeScale.display),
                          ),
                          const SizedBox(height: 12),
                          Semantics(
                            label: 'Cakes served ${s.served}',
                            excludeSemantics: true,
                            child: Column(
                              children: [
                                Text(fmtInt(s.served), style: TypeScale.clock.copyWith(fontSize: 64, height: 1.0)),
                                Text('Cakes served', style: TypeScale.heading),
                              ],
                            ),
                          ),
                          if (a.newBestCakes || a.newBestPoints) ...[
                            const SizedBox(height: 8),
                            const Center(child: NewBestTag()),
                          ],
                          const SizedBox(height: 16),
                          Plate(
                            tilt: -0.6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                StatLine('Points', fmtInt(s.points)),
                                StatLine('Longest flow', '×${s.longestFlow}'),
                                StatLine('Sugar Rushes', fmtInt(s.sugarRushes)),
                                if (lines.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text('Milestones', style: TypeScale.heading.copyWith(fontSize: 18)),
                                  for (final l in lines)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        l.text,
                                        style: TypeScale.body.copyWith(
                                          fontWeight: l.tips == null ? FontWeight.w400 : FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                                const SizedBox(height: 8),
                                TipsBlock(report: a.report, lines: otherTips),
                                if (a.report.newRibbons.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  NewRibbons(ids: a.report.newRibbons),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              ResultButtons(
                primary: CherryButton(label: 'Rush Again', expand: true, onPressed: _again),
                secondary: [InkButton(label: 'Shop Front', expand: true, onPressed: () => goShop(context))],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The shop sign on its hook: it shows OPEN, turns over (OPEN -> CLOSED, the
/// face swaps when it is edge-on), then swings to rest on its string.
/// [t] runs 0..1 over the flip controller; calm motion jumps to 1.
class _FlipSign extends StatelessWidget {
  const _FlipSign({required this.t, required this.height});
  final double t;
  final double height;

  // 0..0.15 hold OPEN, 0.15..0.6 turn over, 0.6..1 damped swing.
  static const _turnStart = 0.15, _turnEnd = 0.6;

  @override
  Widget build(BuildContext context) {
    final turn = Curves.easeInOutCubic.transform(((t - _turnStart) / (_turnEnd - _turnStart)).clamp(0.0, 1.0));
    final angle = turn * math.pi;
    final closedSide = angle > math.pi / 2;
    final swingT = ((t - _turnEnd) / (1 - _turnEnd)).clamp(0.0, 1.0);
    final swing = t < _turnEnd ? 0.0 : 0.07 * (1 - swingT) * math.sin(swingT * math.pi * 3);
    final face = closedSide
        ? Image.asset('assets/art/closed_sign.png', fit: BoxFit.contain, excludeFromSemantics: true)
        : const _OpenFace();
    return Semantics(
      label: closedSide ? 'Closed' : 'Open',
      image: true,
      child: Transform(
        alignment: Alignment.topCenter,
        transform: Matrix4.rotationZ(swing),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            // The back face is drawn turned the rest of the way, so it reads.
            ..rotateY(closedSide ? angle - math.pi : angle),
          child: face,
        ),
      ),
    );
  }
}

/// The OPEN side of the sign, drawn in code: a paper board on a string.
class _OpenFace extends StatelessWidget {
  const _OpenFace();

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 500 / 300,
    child: CustomPaint(
      painter: _OpenFacePainter(),
      child: Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('OPEN', style: TypeScale.display.copyWith(color: Palette.mintDeep)),
          ),
        ),
      ),
    ),
  );
}

class _OpenFacePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = Palette.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final hook = Offset(size.width / 2, 3);
    final board = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.1, size.height * 0.28, size.width * 0.8, size.height * 0.66),
      const Radius.circular(10),
    );
    canvas.drawLine(hook, Offset(board.left + 24, board.top), ink);
    canvas.drawLine(hook, Offset(board.right - 24, board.top), ink);
    canvas.drawCircle(hook, 3, Paint()..color = Palette.board);
    canvas.drawRRect(board, Paint()..color = Palette.paper);
    canvas.drawRRect(board, ink);
  }

  @override
  bool shouldRepaint(_OpenFacePainter old) => false;
}
