import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../data/campaign_index.dart';
import '../data/pantry_catalog.dart';
import '../data/progress_store.dart';
import '../data/ribbon_defs.dart';
import '../data/store_scope.dart';
import '../engine/orders.dart';
import '../routes.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/frosting_painter.dart';
import '../widgets/icon_img.dart';
import '../widgets/swirls.dart';
import 'flow/flow_util.dart';

/// The Shop Front hub (GDD §6.2): an illustrated storefront that *is* the
/// navigation. Every region is one tappable target with a Semantics label.
///
/// Refreshes the candle streak whenever it shows: on first build, on return
/// from any route it pushed, and on app resume (GDD §5.1).
class ShopFrontScreen extends StatefulWidget {
  const ShopFrontScreen({super.key});

  @override
  State<ShopFrontScreen> createState() => _ShopFrontScreenState();
}

/// Width of the facade art in source pixels; every scene position below is
/// in these units and scaled to the screen.
const double _artW = 1080, _artH = 1920;

class _ShopFrontScreenState extends State<ShopFrontScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  ProgressStore? _fallback;
  bool _first = true;

  /// Ambient loop, 12 s: the awning sways ±1.5° every 3 s, steam curls rise
  /// every 3 s, one window cake turns once every 6 s. Off with calm motion.
  late final AnimationController _ambient = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  /// Phase (0..1) of a loop that runs [times] per ambient cycle.
  double _phase(int times) => (_ambient.value * times) % 1.0;

  ProgressStore get _store => StoreScope.maybeOf(context) ?? (_fallback ??= ProgressStore.memory());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_first) {
      _first = false;
      // The store notifies listeners; never during this build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh();
      });
    }
    if (calmMotion(context)) {
      _ambient.stop();
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    Audio.instance.music(MusicTrack.shop);
    await _store.refreshStreak(DateTime.now());
    if (mounted) setState(() {});
  }

  void _tap() {
    Audio.instance.play(Sfx.uiTap);
    Haptics.tap();
  }

  Future<void> _go(String route, [Object? args]) async {
    _tap();
    await Navigator.of(context).pushNamed(route, arguments: args);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final calm = calmMotion(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Palette.paper,
      body: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(builder: (context, k) => _scene(context, store, k, calm)),
            ),
          ),
          _counter(store, calm, bottomInset),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ scene

  Widget _scene(BuildContext context, ProgressStore store, BoxConstraints k, bool calm) {
    final w = k.maxWidth, h = k.maxHeight;
    // Cover the area, anchored to the bottom: on short screens the plain
    // wall above the window is what gets cropped.
    final s = math.max(w / _artW, h / _artH);
    final left = (w - _artW * s) / 2, top = h - _artH * s;
    Rect fr(double x0, double y0, double x1, double y1) =>
        Rect.fromLTRB(left + x0 * s, top + y0 * s, left + x1 * s, top + y1 * s);

    final glass = fr(135, 535, 945, 1048);
    final awnH = math.min(w * 300 / _artW * 0.8, 96.0);
    final awnTop = math.max(0.0, glass.top - awnH + 16);
    final windowTop = math.max(glass.top, awnTop + awnH - 6);
    // Room on the plain wall between the cornice and the awning for the sign.
    final wallTop = math.max(0.0, fr(0, 130, 0, 130).top);
    final signOnWall = awnTop - wallTop >= 64;
    final door = fr(300, 1130, 780, 1700);
    // The walls beside the door, kept inside the screen when the art is cropped.
    final lw = fr(30, 1140, 300, 1640), rw = fr(790, 1140, 1036, 1640);
    final leftWall = Rect.fromLTRB(math.max(lw.left, 6), lw.top, lw.right, lw.bottom);
    final rightWall = Rect.fromLTRB(rw.left, rw.top, math.min(rw.right, w - 6), rw.bottom);

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned.fromRect(
          rect: fr(0, 0, _artW, _artH),
          child: Image.asset('assets/art/shop_facade.png', fit: BoxFit.fill, excludeFromSemantics: true),
        ),
        Positioned.fromRect(
          rect: Rect.fromLTRB(glass.left, windowTop, glass.right, glass.bottom),
          child: _windowRegion(store, calm),
        ),
        if (signOnWall)
          Positioned(left: w * 0.14, right: w * 0.14, top: (awnTop + wallTop) / 2 - 26, height: 52, child: _sign()),
        Positioned(
          left: 0,
          right: 0,
          top: awnTop,
          height: awnH,
          child: _awning(store, calm, withSign: !signOnWall),
        ),
        Positioned.fromRect(rect: leftWall, child: _chalkboard(store)),
        Positioned.fromRect(rect: door, child: _door(store)),
        Positioned.fromRect(rect: rightWall, child: _bell(store)),
      ],
    );
  }

  Widget _region({required String label, required VoidCallback? onTap, required Widget child}) =>
      _PressRegion(label: label, onTap: onTap, child: child);

  /// The shop sign. It hangs on the wall above the awning when there is
  /// room (tall screens), otherwise it sits on the awning itself.
  Widget _sign() => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.paper,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: Palette.ink, width: 1.5),
      boxShadow: [BoxShadow(color: Palette.ink.withValues(alpha: 0.18), offset: const Offset(0, 3), blurRadius: 6)],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Sprinkleforge Bakery', style: TypeScale.heading.copyWith(fontSize: 24)),
      ),
    ),
  );

  Widget _awning(ProgressStore store, bool calm, {required bool withSign}) {
    final pattern = store.equipped(PantryCategory.awnings).replaceFirst('awn_', '');
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ambient,
        builder: (_, child) => Transform.rotate(
          alignment: Alignment.topCenter,
          angle: calm ? 0 : math.sin(_phase(4) * 2 * math.pi) * 1.5 * math.pi / 180,
          child: child,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/art/awning_$pattern.png', fit: BoxFit.fill, excludeFromSemantics: true),
            if (withSign)
              Align(
                alignment: const Alignment(0, -0.35),
                child: FractionallySizedBox(widthFactor: 0.72, heightFactor: 0.46, child: _sign()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _windowRegion(ProgressStore store, bool calm) {
    final cakes = store.window.take(6).toList();
    final n = store.window.length;
    return _region(
      label: n == 1 ? 'The Window, 1 cake' : 'The Window, $n cakes',
      onTap: () => _go(Routes.window),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        child: cakes.isEmpty
            ? Column(
                children: [
                  Expanded(
                    child: Center(
                      child: FitWidth(
                        child: Text(
                          'Serve a cake with two swirls to fill the window.',
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          style: TypeScale.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  _shelf(),
                ],
              )
            : Column(
                children: [
                  for (var row = 0; row < 2; row++) ...[
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = row * 3; i < row * 3 + 3; i++)
                            Expanded(
                              child: i < cakes.length
                                  ? _windowCake(cakes[i], turning: i == 0 && !calm)
                                  : const SizedBox(),
                            ),
                        ],
                      ),
                    ),
                    _shelf(),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _shelf() => SizedBox(
    height: 8,
    width: double.infinity,
    child: Image.asset('assets/art/shelf.png', fit: BoxFit.fill, excludeFromSemantics: true),
  );

  Widget _windowCake(WindowCake c, {required bool turning}) => LayoutBuilder(
    builder: (context, k) {
      final hByW = k.maxWidth / 0.62;
      final h = math.max(8.0, math.min(k.maxHeight - 2, hByW));
      final cake = PipedCake(runs: c.runs, endTime: c.endTime, tip: c.tip, stand: c.stand, height: h);
      final body = !turning
          ? cake
          : RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ambient,
                builder: (_, child) => Transform(
                  alignment: Alignment.center,
                  // A turntable turn: narrow as the side faces out, never flat.
                  transform: Matrix4.diagonal3Values(0.82 + 0.18 * math.cos(_phase(2) * 2 * math.pi), 1, 1),
                  child: child,
                ),
                child: cake,
              ),
            );
      return Align(alignment: Alignment.bottomCenter, child: body);
    },
  );

  Widget _chalkboard(ProgressStore store) {
    final today = ymd(DateTime.now());
    final sp = store.special;
    final open = store.specialOpen;
    final pipedToday = sp.day == today && sp.dayStars > 0;
    final candles = countOf(sp.streak, 'candle', 'candles');
    const chalk = Palette.paper;
    final label = !open
        ? "Today's Special, opens after order 5"
        : "Today's Special, ${sp.streak} candle streak${pipedToday ? ', piped today' : ''}";
    return _region(
      label: label,
      onTap: open ? () => _go(Routes.orderCard, const OrderCardArgs.special()) : null,
      child: Center(
        child: AspectRatio(
          aspectRatio: 360 / 420,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset('assets/art/chalkboard.png', fit: BoxFit.contain, excludeFromSemantics: true),
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: const Alignment(0, -0.7),
                  widthFactor: 0.8,
                  heightFactor: 0.56,
                  child: FitWidth(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          "Today's\nSpecial",
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: TypeScale.heading.copyWith(color: chalk, fontSize: 17),
                        ),
                        const SizedBox(height: 4),
                        if (!open)
                          _chalkLine('padlock', 'Opens after\norder 5', stacked: true)
                        else ...[
                          _chalkLine('candle', candles),
                          if (pipedToday) _chalkLine('check', 'Piped today'),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One chalk line: icon and text on one line (scaled down if the board is
  /// narrow), or stacked when [stacked] so a longer line can wrap.
  Widget _chalkLine(String icon, String text, {bool stacked = false}) {
    final style = TypeScale.caption.copyWith(color: Palette.paper, fontSize: 14, fontWeight: FontWeight.w800);
    final img = IconImg(icon, size: 18, color: Palette.paper);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: stacked
          ? Column(
              children: [
                img,
                Text(text, maxLines: 3, textAlign: TextAlign.center, style: style),
              ],
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  img,
                  const SizedBox(width: 4),
                  Text(text, style: style),
                ],
              ),
            ),
    );
  }

  Widget _door(ProgressStore store) {
    final next = store.nextOrder;
    final allServed = next > campaignOrders;
    final sub = allServed ? 'All orders served' : 'Next: $next · ${orderTitle(next)}';
    final got = store.totalStars;
    return _region(
      label: allServed ? 'Order Books, all orders served' : 'Order Books, next order $next',
      onTap: () => _go(Routes.books, BooksArgs(book: allServed ? books.length - 1 : bookIndexOf(next))),
      // The plate hangs over the door's glass and panel.
      child: FractionallySizedBox(
        alignment: const Alignment(0, 0.55),
        widthFactor: 0.9,
        heightFactor: 0.74,
        child: Transform.rotate(
          angle: -0.8 * math.pi / 180,
          child: _DoorPlate(sub: sub, got: got),
        ),
      ),
    );
  }

  Widget _bell(ProgressStore store) {
    final open = store.rushOpen;
    final best = store.rush.bestCakes;
    return _region(
      label: open ? 'Lunch Rush, best ${best == 1 ? '1 cake' : '$best cakes'}' : 'Lunch Rush, opens after order 9',
      onTap: open ? () => _go(Routes.orderCard, const OrderCardArgs.rush()) : null,
      child: Column(
        children: [
          Expanded(
            flex: 5,
            child: Opacity(
              opacity: open ? 1 : 0.55,
              child: Image.asset('assets/art/service_bell.png', fit: BoxFit.contain, excludeFromSemantics: true),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            flex: 3,
            child: _Tag(
              child: FitWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lunch Rush',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TypeScale.button.copyWith(fontSize: 16),
                    ),
                    if (!open)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const IconImg('padlock', size: 16),
                          Text(
                            'Opens after\norder 9',
                            maxLines: 3,
                            textAlign: TextAlign.center,
                            style: TypeScale.caption.copyWith(color: Palette.ink),
                          ),
                        ],
                      )
                    else if (best > 0)
                      Text(
                        'Best: ${countOf(best, 'cake', 'cakes')}',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TypeScale.caption.copyWith(color: Palette.ink),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- counter

  Widget _counter(ProgressStore store, bool calm, double bottomInset) {
    final tips = store.tips;
    final earned = store.ribbons.length;
    final total = ribbonDefs.length;
    final unseen = store.unseenRibbons > 0;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Palette.paperDeep,
        border: Border(top: BorderSide(color: Palette.board, width: 5)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + bottomInset),
        child: SizedBox(
          height: 92,
          child: Row(
            children: [
              Expanded(
                child: _region(
                  label: tips == 1 ? 'Tip jar, 1 tip' : 'Tip jar, $tips tips',
                  onTap: () => _go(Routes.pantry),
                  child: _counterItem('tip_jar', countOf(tips, 'tip', 'tips')),
                ),
              ),
              Expanded(child: ExcludeSemantics(child: _teapot(calm))),
              Expanded(
                child: _region(
                  label: 'Ribbon board, $earned of $total ribbons',
                  onTap: () {
                    store.markRibbonsSeen();
                    _go(Routes.ribbons);
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(child: _counterItem('ribbon_board', '$earned/$total')),
                      if (unseen) const Positioned(top: 0, right: 2, child: _NewTag()),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _region(
                  label: 'Apron hook, the Back Room',
                  onTap: () => _go(Routes.backRoom),
                  child: _counterItem('apron_hook', 'The Back Room'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _counterItem(String art, String label) => Column(
    children: [
      Expanded(child: Image.asset('assets/art/$art.png', fit: BoxFit.contain, excludeFromSemantics: true)),
      const SizedBox(height: 2),
      SizedBox(
        height: 34,
        child: FitWidth(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TypeScale.caption.copyWith(color: Palette.ink, fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
      ),
    ],
  );

  Widget _teapot(bool calm) => Column(
    children: [
      Expanded(
        flex: 2,
        child: calm
            ? const SizedBox()
            : RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _ambient,
                  builder: (_, _) => CustomPaint(painter: _SteamPainter(_phase(4)), size: Size.infinite),
                ),
              ),
      ),
      Expanded(flex: 3, child: Image.asset('assets/art/teapot.png', fit: BoxFit.contain, excludeFromSemantics: true)),
      const SizedBox(height: 8),
    ],
  );
}

/// The framed "Order Books" plate on the door (the primary action).
class _DoorPlate extends StatelessWidget {
  const _DoorPlate({required this.sub, required this.got});
  final String sub;
  final int got;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DoorPlatePainter(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: FitWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Order Books', textAlign: TextAlign.center, maxLines: 2, style: TypeScale.heading),
            const SizedBox(height: 4),
            Text(
              sub,
              textAlign: TextAlign.center,
              maxLines: 3,
              style: TypeScale.caption.copyWith(color: Palette.ink, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Swirl(earned: true, size: 20),
                const SizedBox(width: 6),
                Flexible(child: Text('$got / $campaignSwirls', style: TypeScale.hud.copyWith(fontSize: 16))),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _DoorPlatePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(6));
    canvas.drawRRect(
      r.shift(const Offset(0, 3)),
      Paint()
        ..color = Palette.ink.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawRRect(r, Paint()..color = Palette.paper);
    canvas.drawRRect(
      r.deflate(0.75),
      Paint()
        ..color = Palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final tick = Paint()
      ..color = Palette.ink
      ..strokeWidth = 1.2;
    const l = 7.0, o = 5.0;
    for (final c in [
      const Offset(o, o),
      Offset(size.width - o, o),
      Offset(o, size.height - o),
      Offset(size.width - o, size.height - o),
    ]) {
      canvas.drawLine(c.translate(-l / 2, 0), c.translate(l / 2, 0), tick);
      canvas.drawLine(c.translate(0, -l / 2), c.translate(0, l / 2), tick);
    }
  }

  @override
  bool shouldRepaint(_DoorPlatePainter old) => false;
}

/// A small paper hang-tag under the bell.
class _Tag extends StatelessWidget {
  const _Tag({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.paper,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Palette.ink, width: 1.5),
    ),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: child),
  );
}

/// The piped "new" tag on the ribbon board.
class _NewTag extends StatelessWidget {
  const _NewTag();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.pink,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Palette.pinkDeep, width: 1.5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      child: Text(
        'new',
        style: TypeScale.caption.copyWith(color: Palette.ink, fontWeight: FontWeight.w800),
      ),
    ),
  );
}

/// Two steam curls rising from the teapot: each starts as a thin wisp at
/// the spout, curls wider as it rises and fades out at the top.
class _SteamPainter extends CustomPainter {
  _SteamPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 2; i++) {
      final phase = (t + i * 0.5) % 1.0;
      final x0 = size.width * (0.44 + i * 0.12);
      final rise = phase * size.height * 0.35;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      const steps = 16;
      Offset? prev;
      for (var k = 0; k <= steps; k++) {
        final f = k / steps;
        final y = size.height * (1 - f * 0.75) - rise;
        final amp = 2 + f * 6; // the curl opens up as it rises
        final x = x0 + math.sin(f * math.pi * 2.2 + phase * math.pi * 2 + i) * amp;
        final p = Offset(x, y);
        if (prev != null) {
          // Fade in at the spout and out at the top.
          final a = math.sin(math.pi * phase) * (1 - f) * 0.75;
          paint.color = Palette.inkSoft.withValues(alpha: a.clamp(0.0, 1.0));
          canvas.drawLine(prev, p, paint);
        }
        prev = p;
      }
    }
  }

  @override
  bool shouldRepaint(_SteamPainter old) => old.t != t;
}

/// A hub region: one Semantics button that squashes on press (0.96, 80 ms)
/// and overshoots on release (easeOutBack, 220 ms). Calm motion: no scaling.
class _PressRegion extends StatefulWidget {
  const _PressRegion({required this.label, required this.onTap, required this.child});
  final String label;
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_PressRegion> createState() => _PressRegionState();
}

class _PressRegionState extends State<_PressRegion> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final calm = calmMotion(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: calm || !_down ? 1 : 0.96,
          duration: _down ? Motion.press : Motion.release,
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}
