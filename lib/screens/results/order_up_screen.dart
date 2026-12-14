import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../audio/haptics.dart';
import '../../audio/sfx.dart';
import '../../data/campaign_index.dart';
import '../../data/pantry_catalog.dart';
import '../../data/progress_store.dart';
import '../../data/store_scope.dart';
import '../../engine/model.dart';
import '../../routes.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';
import '../../widgets/frosting_painter.dart';
import '../../widgets/icon_img.dart';
import '../../widgets/plate.dart';
import '../../widgets/swirls.dart';
import '../flow/flow_util.dart';
import 'result_parts.dart';

/// Order Up! (GDD §6.7): the cake slides onto its stand and turns, three
/// swirls are piped one by one, then the results plate. Calm motion: all
/// appears at once.
class OrderUpScreen extends StatefulWidget {
  const OrderUpScreen({super.key, required this.args});
  final OrderUpArgs args;

  @override
  State<OrderUpScreen> createState() => _OrderUpScreenState();
}

class _OrderUpScreenState extends State<OrderUpScreen> with SingleTickerProviderStateMixin {
  // Timeline (seconds): the cake slides in on its stand 0..0.5 (easeOutBack,
  // a small settle), turns once on the turntable 0.4..1.0, then the swirls
  // are piped one by one from 1.0 (350 ms each, 150 ms apart; DESIGN_LANGUAGE
  // motion table), then the plate.
  static const _slideEnd = 0.5, _turnStart = 0.4, _slide = 1.0, _swirlEach = 0.35, _swirlGap = 0.15;
  static const _total = _slide + 3 * _swirlEach + 2 * _swirlGap + 0.5;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_total * 1000).round()),
  );
  final Set<int> _popped = {};
  bool _plateCued = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Audio.instance.play(Sfx.orderUp);
    if (calmMotion(context)) {
      _c.value = 1;
      final earned = widget.args.result.stars;
      if (earned > 0) Audio.instance.play(Sfx.swirl);
      _popped.addAll(List.generate(3, (i) => i));
      _cuePlate();
    } else {
      _c.addListener(_onTick);
      _c.forward();
    }
  }

  void _onTick() {
    final t = _c.value * _total;
    for (var i = 0; i < 3; i++) {
      if (!_popped.contains(i) && _swirlProgress(i, t) >= 1) {
        _popped.add(i);
        if (i < widget.args.result.stars) {
          Audio.instance.play(Sfx.swirl);
          Haptics.neat();
        }
      }
    }
    if (t >= _total - 0.5) _cuePlate();
  }

  /// Tips, new best and ribbons sound once, as the plate arrives.
  void _cuePlate() {
    if (_plateCued) return;
    _plateCued = true;
    final r = widget.args.report;
    if (r.tipsEarned > 0) Audio.instance.play(Sfx.tips);
    if (r.newBest) Audio.instance.play(Sfx.newBest);
    if (r.newRibbons.isNotEmpty) Audio.instance.play(Sfx.ribbon);
    if (_opensSomething) Audio.instance.play(Sfx.unlock);
  }

  /// First serve of order 5 opens Today's Special; the last order of a book
  /// opens the next book (and order 9 also opens Lunch Rush).
  bool get _opensSomething {
    final a = widget.args;
    if (a.mode != PlayMode.order || !a.report.firstServe) return false;
    final n = a.order!;
    return n == 5 || (n < campaignOrders && bookRanges.any((b) => b.$2 == n));
  }

  double _swirlProgress(int i, double t) => ((t - _slide - i * (_swirlEach + _swirlGap)) / _swirlEach).clamp(0.0, 1.0);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- actions

  bool get _isOrder => widget.args.mode == PlayMode.order;
  bool get _lastOrder => _isOrder && widget.args.order == campaignOrders;

  void _next() {
    final n = widget.args.order!;
    if (n >= campaignOrders) {
      _backToBooks();
      return;
    }
    // The Order Card is a shop-music screen (see popToOrPush).
    Audio.instance.music(MusicTrack.shop);
    Navigator.of(context).pushNamedAndRemoveUntil(
      Routes.orderCard,
      (r) => r.settings.name == Routes.books || r.settings.name == Routes.shop,
      arguments: OrderCardArgs.order(n + 1),
    );
  }

  void _backToBooks() {
    final n = widget.args.order ?? 1;
    popToOrPush(context, Routes.books, arguments: BooksArgs(book: bookIndexOf(n)));
  }

  void _again() {
    final a = widget.args;
    final pipe = a.mode == PlayMode.special ? PipeArgs.special(dateOnly(DateTime.now())) : PipeArgs.order(a.order!);
    Navigator.of(context).pushReplacementNamed(Routes.pipe, arguments: pipe);
  }

  // Android back goes where the secondary action goes (GDD §7).
  void _back() => _isOrder ? _backToBooks() : goShop(context);

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final a = widget.args;
    final r = a.result;
    final rep = a.report;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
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
                    final cakeH = math.min(220.0, k.maxHeight * 0.36);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, _) {
                          final t = _c.value * _total;
                          final slide = Curves.easeOutBack.transform((t / _slideEnd).clamp(0.0, 1.0));
                          final turn = Curves.easeInOutCubic.transform(
                            ((t - _turnStart) / (_slide - _turnStart)).clamp(0.0, 1.0),
                          );
                          // One turn of the turntable: the cake narrows as its side faces us.
                          final turnScale = 0.82 + 0.18 * math.cos(turn * 2 * math.pi);
                          final plate = ((t - (_total - 0.5)) / 0.4).clamp(0.0, 1.0);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Semantics(
                                header: true,
                                child: Text('Order Up!', textAlign: TextAlign.center, style: TypeScale.display),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                a.title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: TypeScale.heading.copyWith(color: Palette.inkSoft),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: cakeH,
                                child: Center(
                                  child: Transform(
                                    alignment: Alignment.bottomCenter,
                                    transform: Matrix4.translationValues((1 - slide) * k.maxWidth * 0.6, 0, 0)
                                      ..multiply(Matrix4.diagonal3Values(turnScale, 1, 1)),
                                    child: PipedCake(
                                      runs: r.piped,
                                      endTime: r.endTime,
                                      tip: store.equipped(PantryCategory.tips),
                                      stand: store.equipped(PantryCategory.stands),
                                      height: cakeH,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Semantics(
                                label: '${r.stars} of 3 swirls',
                                excludeSemantics: true,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (var i = 0; i < 3; i++) ...[
                                      if (i > 0) const SizedBox(width: 12),
                                      Swirl(
                                        earned: i < r.stars,
                                        size: 44,
                                        progress: i < r.stars ? _swirlProgress(i, t) : 1,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Opacity(opacity: plate, child: _plate(rep)),
                            ],
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
              ResultButtons(
                primary: _isOrder
                    ? CherryButton(
                        label: _lastOrder ? 'Back to the Books' : 'Next Order',
                        expand: true,
                        onPressed: _next,
                      )
                    : CherryButton(label: 'Pipe Again', expand: true, onPressed: _again),
                secondary: [
                  if (_isOrder) InkButton(label: 'Pipe Again', expand: true, onPressed: _again),
                  InkButton(label: 'Shop Front', expand: true, onPressed: () => goShop(context)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _plate(ResultReport rep) {
    final a = widget.args;
    final r = a.result;
    return Plate(
      tilt: 0.6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rep.addedToWindow || rep.newBest)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [if (rep.newBest) const NewBestTag(), if (rep.addedToWindow) const _WindowTag()],
              ),
            ),
          if (a.mode == PlayMode.special)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const IconImg('candle', size: 24),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      rep.streak == 1 ? 'Streak: 1 candle!' : 'Streak: ${rep.streak} candles!',
                      maxLines: 2,
                      style: TypeScale.heading.copyWith(fontSize: 18),
                    ),
                  ),
                ],
              ),
            ),
          StatLine('Accuracy', '${(r.accuracy * 100).round()}%'),
          StatLine('Points', fmtInt(r.points)),
          StatLine('Longest flow', '×${r.longestFlow}'),
          StatLine('Neat marks', fmtInt(r.neat)),
          StatLine('Golden cherries', fmtInt(r.goldenNeat), icon: 'cherry', iconColor: Palette.gold),
          const SizedBox(height: 4),
          TipsBlock(report: rep),
          if (rep.newRibbons.isNotEmpty) ...[const SizedBox(height: 12), NewRibbons(ids: rep.newRibbons)],
        ],
      ),
    );
  }
}

/// "Off to the window!" tag.
class _WindowTag extends StatelessWidget {
  const _WindowTag();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.paper,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Palette.mintDeep, width: 1.5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Text(
        'Off to the window!',
        style: TypeScale.caption.copyWith(color: Palette.mintDeep, fontWeight: FontWeight.w800, fontSize: 14),
      ),
    ),
  );
}
