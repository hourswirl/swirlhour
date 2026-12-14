import 'package:flutter/material.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../data/campaign_index.dart';
import '../data/progress_store.dart';
import '../data/store_scope.dart';
import '../engine/orders.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/buttons.dart';
import '../widgets/dotted.dart';
import '../widgets/icon_img.dart';
import '../widgets/plate.dart';
import '../widgets/swirls.dart';
import 'flow/flow_util.dart';

/// Order Books (GDD §6.3): a side rail of four cloth book tabs and one
/// column of numbered order plates, opened scrolled to the next order.
class OrderBooksScreen extends StatefulWidget {
  const OrderBooksScreen({super.key, required this.args});
  final BooksArgs args;

  @override
  State<OrderBooksScreen> createState() => _OrderBooksScreenState();
}

class _OrderBooksScreenState extends State<OrderBooksScreen> {
  int? _book;
  final _nextKey = GlobalKey();
  bool _scrolled = false;

  int _initialBook(ProgressStore store) {
    final next = store.nextOrder.clamp(1, campaignOrders);
    final asked = widget.args.book;
    if (asked != null && store.isBookOpen(asked)) return asked;
    return bookIndexOf(next);
  }

  void _scrollToNext() {
    if (_scrolled) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _nextKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3);
    });
  }

  void _select(int b) {
    Audio.instance.play(Sfx.uiTap);
    Haptics.tap();
    setState(() {
      _book = b;
      _scrolled = true; // only the first opening scrolls by itself
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final book = _book ??= _initialBook(store);
    _scrollToNext();
    return Scaffold(
      backgroundColor: Palette.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 20, 4),
              child: Row(
                children: [
                  const BackArrow(),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(header: true, child: Text('Order Books', maxLines: 1, style: TypeScale.title)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 104,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(8, 8, 0, 16),
                      child: Column(
                        children: [
                          for (final b in books)
                            _BookTab(
                              info: b,
                              selected: b.index == book,
                              open: store.isBookOpen(b.index),
                              got: store.starsInBook(b.index),
                              onTap: () => _select(b.index),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        border: Border(left: BorderSide(color: Palette.ink, width: 1.5)),
                      ),
                      child: _orderList(store, books[book]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _orderList(ProgressStore store, BookInfo b) {
    final next = store.nextOrder;
    // Not lazy (a book has at most 14 plates): the next order's plate must
    // exist on the first frame so the page can open scrolled to it.
    return SingleChildScrollView(
      key: PageStorageKey('book-${b.index}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 4),
          child: Text(b.name, style: TypeScale.heading, maxLines: 2),
        ),
        for (var n = b.first; n <= b.last; n++)
          Padding(
            key: n == next ? _nextKey : null,
            padding: const EdgeInsets.only(bottom: 12),
            child: _OrderPlate(
              number: n,
              open: store.isOrderOpen(n),
              isNext: n == next,
              record: store.order(n),
              onTap: () => Navigator.of(context).pushNamed(Routes.orderCard, arguments: OrderCardArgs.order(n)),
            ),
          ),
        ],
      ),
    );
  }
}

/// A cloth tab on the side rail: book number, name and swirls, or a ribbon
/// tie and "Opens after order N" when locked.
class _BookTab extends StatelessWidget {
  const _BookTab({
    required this.info,
    required this.selected,
    required this.open,
    required this.got,
    required this.onTap,
  });
  final BookInfo info;
  final bool selected;
  final bool open;
  final int got;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = info.count * 3;
    final opensAfter = info.first - 1;
    final text = open ? Palette.ink : Palette.inkSoft;
    return Semantics(
      button: true,
      selected: selected,
      enabled: open,
      label: open ? '${info.name}, $got of $total swirls' : '${info.name}, opens after order $opensAfter',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open && !selected ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? Palette.paper : Palette.paperDeep,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                border: Border(
                  left: const BorderSide(color: Palette.ink, width: 1.5),
                  top: const BorderSide(color: Palette.ink, width: 1.5),
                  bottom: const BorderSide(color: Palette.ink, width: 1.5),
                  right: selected ? BorderSide.none : const BorderSide(color: Palette.ink, width: 1.5),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${info.index + 1}', style: TypeScale.hud.copyWith(fontSize: 22, color: text)),
                    Text(
                      info.name,
                      maxLines: 2,
                      style: TypeScale.caption.copyWith(color: text, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    if (open)
                      Row(
                        children: [
                          const Swirl(earned: true, size: 16),
                          const SizedBox(width: 4),
                          Flexible(child: Text('$got/$total', style: TypeScale.hud.copyWith(fontSize: 14))),
                        ],
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const IconImg('padlock', size: 16, color: Palette.inkSoft),
                          const SizedBox(width: 3),
                          Flexible(
                            child: Text(
                              'Opens after order $opensAfter',
                              maxLines: 3,
                              style: TypeScale.caption.copyWith(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One numbered order plate. Locked: the number only, dotted, with a padlock.
class _OrderPlate extends StatelessWidget {
  const _OrderPlate({
    required this.number,
    required this.open,
    required this.isNext,
    required this.record,
    required this.onTap,
  });
  final int number;
  final bool open;
  final bool isNext;
  final OrderRecord? record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = orderInfo(number).title;
    if (!open) {
      return Semantics(
        label: 'Fig. $number, locked',
        excludeSemantics: true,
        child: DottedBox(
          color: Palette.inkSoft,
          radius: 6,
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Text('Fig. $number', style: TypeScale.caption.copyWith(fontSize: 15)),
                  const Spacer(),
                  const IconImg('padlock', size: 22, color: Palette.inkSoft),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final stars = record?.stars ?? 0;
    final plate = Plate(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      color: isNext ? Palette.paper : Palette.paperDeep,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Fig. $number · ', style: TypeScale.caption),
                TextSpan(text: title, style: TypeScale.heading.copyWith(fontSize: 18)),
              ],
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SwirlRow(stars: stars, size: 22),
              if (record != null) Text('Best: ${fmtInt(record!.best)}', style: TypeScale.caption),
            ],
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      label: 'Fig. $number · $title, $stars of 3 swirls${isNext ? ', pipe here' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Audio.instance.play(Sfx.uiTap);
          Haptics.tap();
          onTap();
        },
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (isNext) const _PipeHere(), plate]),
      ),
    );
  }
}

/// The dotted "pipe here" pointer above the next order.
class _PipeHere extends StatelessWidget {
  const _PipeHere();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4, left: 4),
    child: Row(
      children: [
        Text(
          'pipe here',
          style: TypeScale.caption.copyWith(color: Palette.pinkDeep, fontWeight: FontWeight.w800, fontSize: 14),
        ),
        const SizedBox(width: 6),
        const SizedBox(width: 44, height: 20, child: CustomPaint(painter: _ArrowPainter())),
      ],
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * 0.35;
    final path = Path()
      ..moveTo(0, y)
      ..quadraticBezierTo(size.width * 0.7, y, size.width * 0.8, size.height);
    paintDottedPath(canvas, path, color: Palette.pinkDeep, dot: 2.6, gap: 4);
    final tip = Offset(size.width * 0.8, size.height);
    final p = Paint()
      ..color = Palette.pinkDeep
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(tip, tip.translate(-6, -5), p);
    canvas.drawLine(tip, tip.translate(4, -7), p);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => false;
}
