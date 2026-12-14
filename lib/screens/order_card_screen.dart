import 'package:flutter/material.dart';

import '../data/progress_store.dart';
import '../data/store_scope.dart';
import '../engine/model.dart';
import '../engine/orders.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/buttons.dart';
import '../widgets/dotted.dart';
import '../widgets/frosting_painter.dart';
import '../widgets/icon_img.dart';
import '../widgets/swirls.dart';
import 'flow/flow_util.dart';
import 'flow/technique_plate.dart';

/// Orders whose first visit shows a technique plate (Fig. A–D).
const Set<int> techniqueOrders = {1, 10, 21, 33};

/// The clock the Order Card reads; tests move it past midnight.
@visibleForTesting
DateTime Function() orderCardClock = DateTime.now;

/// The Order Card (GDD §6.4): a sketch card for a campaign order, with
/// variants for Today's Special (rules, sketch, streak, today's best) and
/// Lunch Rush (rules and bests).
class OrderCardScreen extends StatefulWidget {
  const OrderCardScreen({super.key, required this.args});
  final OrderCardArgs args;

  @override
  State<OrderCardScreen> createState() => _OrderCardScreenState();
}

class _OrderCardScreenState extends State<OrderCardScreen> {
  DateTime _today = dateOnly(orderCardClock());

  /// The cake previewed on the sketch strip (null for Lunch Rush).
  late CakeSpec? _cake = _cakeFor(_today);

  /// Re-checks the date when the app returns to the front, so a card left
  /// open past midnight shows today's Special, not yesterday's.
  AppLifecycleListener? _life;

  CakeSpec? _cakeFor(DateTime day) => switch (widget.args.mode) {
    PlayMode.order => cakeForOrder(widget.args.order!),
    PlayMode.special => cakeForDate(day),
    PlayMode.rush => null,
  };

  /// Moves the card to the current day if the date has changed.
  void _refreshDate() {
    final now = dateOnly(orderCardClock());
    if (now == _today || !mounted) return;
    setState(() {
      _today = now;
      _cake = _cakeFor(now);
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.args.mode == PlayMode.special) _life = AppLifecycleListener(onResume: _refreshDate);
  }

  @override
  void dispose() {
    _life?.dispose();
    super.dispose();
  }

  void _start() {
    // The sketch and the run always show the same day's cake.
    _refreshDate();
    final args = switch (widget.args.mode) {
      PlayMode.order => PipeArgs.order(widget.args.order!),
      PlayMode.special => PipeArgs.special(_today),
      PlayMode.rush => const PipeArgs.rush(),
    };
    Navigator.of(context).pushNamed(Routes.pipe, arguments: args);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final a = widget.args;
    final n = a.order;
    final showTech = a.mode == PlayMode.order && techniqueOrders.contains(n) && !store.techSeen(n!);
    final title = switch (a.mode) {
      PlayMode.order => orderInfo(n!).title,
      PlayMode.special => "Today's Special",
      PlayMode.rush => 'Lunch Rush',
    };
    return Scaffold(
      backgroundColor: Palette.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BackArrow(),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Semantics(
                        header: true,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              if (n != null)
                                TextSpan(text: 'Fig. $n · ', style: TypeScale.caption.copyWith(fontSize: 15)),
                              TextSpan(text: title, style: TypeScale.title),
                            ],
                          ),
                          maxLines: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (a.mode == PlayMode.order)
              Padding(
                padding: const EdgeInsets.fromLTRB(56, 0, 20, 0),
                child: Text(
                  'for ${orderInfo(n!).customer}',
                  maxLines: 2,
                  style: TypeScale.body.copyWith(color: Palette.pinkDeep, fontWeight: FontWeight.w700),
                ),
              ),
            if (showTech)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: TechniquePlate(
                  figure: bookOf(n).figure,
                  line: bookOf(n).technique,
                  onGotIt: () => store.markTechSeen(n),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: switch (a.mode) {
                  PlayMode.rush => _rushBody(store),
                  _ => _sketchBody(store),
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: CherryButton(label: 'Start Piping', expand: true, onPressed: showTech ? null : _start),
            ),
          ],
        ),
      ),
    );
  }

  /// Sketch strip on the left, the card's facts on the right.
  Widget _sketchBody(ProgressStore store) {
    final cake = _cake!;
    final a = widget.args;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, k) => Semantics(
            label: 'Sketch of the cake',
            image: true,
            excludeSemantics: true,
            child: DottedBox(
              radius: 10,
              color: Palette.inkSoft,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: CakeSketch(cake: cake, width: 60, height: (k.maxHeight - 12).clamp(40.0, 2000.0)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: SingleChildScrollView(
            child: a.mode == PlayMode.order ? _orderFacts(store, cake) : _specialFacts(store, cake),
          ),
        ),
      ],
    );
  }

  Widget _orderFacts(ProgressStore store, CakeSpec cake) {
    final n = widget.args.order!;
    final rec = store.order(n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Image.asset(bookOf(n).portrait, width: 104, height: 104, excludeFromSemantics: true),
        const SizedBox(height: 12),
        _CakeFeatures(cake: cake),
        const SizedBox(height: 12),
        _fact('clock', '~${cake.endTime.round()} s'),
        const SizedBox(height: 12),
        SwirlRow(stars: rec?.stars ?? 0, size: 26),
        if (rec != null) ...[
          const SizedBox(height: 6),
          Text('Best: ${fmtInt(rec.best)}', style: TypeScale.body.copyWith(fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }

  Widget _specialFacts(ProgressStore store, CakeSpec cake) {
    final sp = store.special;
    final todayBest = sp.day == ymd(_today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('One new cake every day. Pipe it on days in a row to light candles.', style: TypeScale.body),
        const SizedBox(height: 12),
        _fact('candle', countOf(sp.streak, 'candle', 'candles')),
        const SizedBox(height: 12),
        _CakeFeatures(cake: cake),
        const SizedBox(height: 12),
        _fact('clock', '~${cake.endTime.round()} s'),
        if (todayBest) ...[
          const SizedBox(height: 12),
          SwirlRow(stars: sp.dayStars, size: 26),
          const SizedBox(height: 6),
          Text("Today's best: ${fmtInt(sp.dayBest)}", style: TypeScale.body.copyWith(fontWeight: FontWeight.w700)),
        ],
      ],
    );
  }

  Widget _rushBody(ProgressStore store) {
    final r = store.rush;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: Image.asset('assets/art/service_bell.png', height: 140, excludeFromSemantics: true)),
          const SizedBox(height: 16),
          Text('Beat the clock: every cake you serve buys time. The cakes get faster.', style: TypeScale.body),
          const SizedBox(height: 16),
          _fact('clock', '0:30'),
          if (r.bestCakes > 0 || r.bestPoints > 0) ...[
            const SizedBox(height: 16),
            Text('Best: ${countOf(r.bestCakes, 'cake', 'cakes')}', style: TypeScale.heading),
            const SizedBox(height: 4),
            Text('Points ${fmtInt(r.bestPoints)}', style: TypeScale.body.copyWith(fontWeight: FontWeight.w700)),
          ],
        ],
      ),
    );
  }

  Widget _fact(String icon, String text) => Row(
    children: [
      IconImg(icon, size: 24),
      const SizedBox(width: 8),
      Flexible(child: Text(text, style: TypeScale.hud)),
    ],
  );
}

/// The techniques used in this cake: pink, mint, cream, dots, bells, golden.
class _CakeFeatures extends StatelessWidget {
  const _CakeFeatures({required this.cake});
  final CakeSpec cake;

  @override
  Widget build(BuildContext context) {
    final fs = {for (final m in cake.marks) m.frosting};
    final dots = cake.marks.any((m) => m.kind == MarkKind.dot);
    final golden = cake.marks.any((m) => m.golden);
    final items = <(String, Widget)>[
      for (final f in const [Frosting.pink, Frosting.mint, Frosting.cream])
        if (fs.contains(f))
          (
            switch (f) {
              Frosting.pink => 'Pink',
              Frosting.mint => 'Mint',
              _ => 'Cream',
            },
            CustomPaint(size: const Size(28, 18), painter: _Swatch(f, dot: false)),
          ),
      if (dots) ('Dots', CustomPaint(size: const Size(28, 18), painter: _Swatch(Frosting.pink, dot: true))),
      if (cake.bells.isNotEmpty) ('Bells', const IconImg('bell', size: 24)),
      if (golden) ('Golden cherries', const IconImg('cherry', size: 24, color: Palette.gold)),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (final (label, w) in items)
          Semantics(
            label: label,
            excludeSemantics: true,
            child: SizedBox(height: 28, child: Center(widthFactor: 1, child: w)),
          ),
      ],
    );
  }
}

class _Swatch extends CustomPainter {
  _Swatch(this.f, {required this.dot});
  final Frosting f;
  final bool dot;

  @override
  void paint(Canvas canvas, Size size) {
    final r = dot
        ? Rect.fromCenter(center: size.center(Offset.zero), width: size.height, height: size.height)
        : Offset.zero & size;
    paintFrostingFill(canvas, r, f, radius: dot ? size.height / 2 : 4);
  }

  @override
  bool shouldRepaint(_Swatch old) => old.f != f || old.dot != dot;
}
