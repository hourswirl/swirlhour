import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/progress_store.dart';
import '../data/store_scope.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/dotted.dart';
import '../widgets/frosting_painter.dart';
import '../widgets/swirls.dart';
import 'meta/meta_page.dart';
import 'meta/window_full_view.dart';

/// The Window (GDD §6.10): shelves of saved cakes, three to a shelf, newest
/// first (up to 30). Each cake is re-drawn from its piping record with the
/// tip and stand it was piped with. Tap a cake for the full view.
class WindowScreen extends StatelessWidget {
  const WindowScreen({super.key});

  static const _plank = 16.0;

  @override
  Widget build(BuildContext context) {
    final cakes = StoreScope.of(context).window;
    return MetaPage(
      title: 'The Window',
      trailing: cakes.isEmpty ? null : Text(countOf(cakes.length, 'cake', 'cakes'), style: TypeScale.caption),
      child: cakes.isEmpty ? const _EmptyWindow() : _Shelves(cakes: cakes),
    );
  }
}

class _Shelves extends StatelessWidget {
  const _Shelves({required this.cakes});
  final List<WindowCake> cakes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 10.0;
      final tileW = (c.maxWidth - 40 - gap * 2) / 3;
      // PipedCake is 0.62 as wide as tall; keep shelves short on small phones.
      final cakeH = math.min(tileW / 0.62, math.max(96.0, c.maxHeight * 0.24));
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          for (int r = 0; r < cakes.length; r += 3) ...[
            if (r > 0) const SizedBox(height: 20),
            Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: cakeH,
                  child: const ShelfPlank(height: WindowScreen._plank),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = r; i < r + 3; i++) ...[
                      if (i > r) const SizedBox(width: gap),
                      Expanded(
                        child: i < cakes.length
                            ? _CakeTile(cake: cakes[i], cakeH: cakeH, onTap: () => openWindowCake(context, cakes, i))
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _CakeTile extends StatelessWidget {
  const _CakeTile({required this.cake, required this.cakeH, required this.onTap});
  final WindowCake cake;
  final double cakeH;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '${cake.title}, ${cake.stars} of 3 swirls',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        metaTap();
        onTap();
      },
      child: Column(
        children: [
          SizedBox(
            height: cakeH,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: PipedCake(runs: cake.runs, endTime: cake.endTime, tip: cake.tip, stand: cake.stand, height: cakeH),
            ),
          ),
          const SizedBox(height: WindowScreen._plank + 6),
          Text(
            cake.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TypeScale.caption.copyWith(color: Palette.ink),
          ),
          const SizedBox(height: 4),
          SwirlRow(stars: cake.stars, size: 14, spacing: 2),
        ],
      ),
    ),
  );
}

/// An empty shelf: three dotted stand outlines waiting for cakes.
class _EmptyWindow extends StatelessWidget {
  const _EmptyWindow();

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < 3; i++)
                const SizedBox(
                  width: 60,
                  height: 92,
                  child: DottedBox(radius: 12, color: Palette.inkSoft, child: SizedBox.expand()),
                ),
            ],
          ),
        ),
        const ShelfPlank(),
        const SizedBox(height: 24),
        Text(
          'Serve a cake with two swirls to fill the window.',
          textAlign: TextAlign.center,
          style: TypeScale.body.copyWith(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
