import 'package:flutter/material.dart';

import '../../data/progress_store.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/frosting_painter.dart';
import '../../widgets/icon_img.dart';
import '../../widgets/plate.dart';
import '../../widgets/swirls.dart';
import 'meta_page.dart';

/// Opens the full view of the window cakes at [index] (a fade, calm-aware).
Future<void> openWindowCake(BuildContext context, List<WindowCake> cakes, int index) {
  final calm = calmMotion(context);
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: calm ? Motion.calmTransition : Motion.transition,
      reverseTransitionDuration: calm ? Motion.calmTransition : Motion.transition,
      pageBuilder: (_, _, _) => WindowFullView(cakes: cakes, initial: index),
      transitionsBuilder: (_, anim, _, child) {
        final a = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        if (calm) return FadeTransition(opacity: a, child: child);
        return FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
            child: child,
          ),
        );
      },
    ),
  );
}

/// One window cake large on its stand, with its order title, date, swirls and
/// points on a small plate below; swipe left/right between cakes; back closes.
class WindowFullView extends StatefulWidget {
  const WindowFullView({super.key, required this.cakes, required this.initial});
  final List<WindowCake> cakes;
  final int initial;

  @override
  State<WindowFullView> createState() => _WindowFullViewState();
}

class _WindowFullViewState extends State<WindowFullView> {
  late final PageController _pages = PageController(initialPage: widget.initial);
  late int _at = widget.initial;
  bool _peeked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_peeked) return;
    _peeked = true;
    // Swipe hint: once, the shelf nudges toward the next cake and springs
    // back. Calm motion: no nudge (the arrows still show).
    if (widget.cakes.length > 1 && !calmMotion(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _peek());
    }
  }

  Future<void> _peek() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted || !_pages.hasClients) return;
    final from = _pages.offset;
    final dir = _at < widget.cakes.length - 1 ? 1.0 : -1.0;
    await _pages.animateTo(from + dir * 40, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    if (!mounted || !_pages.hasClients) return;
    await _pages.animateTo(from, duration: Motion.transition, curve: Curves.easeOutBack);
  }

  void _go(int i) {
    if (i < 0 || i >= widget.cakes.length) return;
    final calm = calmMotion(context);
    if (calm) {
      _pages.jumpToPage(i);
    } else {
      _pages.animateToPage(i, duration: Motion.transition, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final many = widget.cakes.length > 1;
    return MetaPage(
      title: 'The Window',
      trailing: Text('${_at + 1} / ${widget.cakes.length}', style: TypeScale.caption),
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.cakes.length,
            onPageChanged: (i) {
              metaTap();
              setState(() => _at = i);
            },
            itemBuilder: (_, i) => _CakePage(cake: widget.cakes[i], fig: i + 1),
          ),
          if (many && _at > 0)
            Positioned(left: 4, top: 0, bottom: 140, child: _Arrow(next: false, onTap: () => _go(_at - 1))),
          if (many && _at < widget.cakes.length - 1)
            Positioned(right: 4, top: 0, bottom: 140, child: _Arrow(next: true, onTap: () => _go(_at + 1))),
        ],
      ),
    );
  }
}

/// A small arrow at the edge of the full view: shows there is a cake that
/// way (the swipe hint) and moves to it when tapped.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.next, required this.onTap});
  final bool next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      button: true,
      label: next ? 'Next cake' : 'Previous cake',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Transform.flip(
              flipX: next,
              child: const IconImg('back', size: 24, color: Palette.inkSoft),
            ),
          ),
        ),
      ),
    ),
  );
}

class _CakePage extends StatelessWidget {
  const _CakePage({required this.cake, required this.fig});
  final WindowCake cake;
  final int fig;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, c) {
              // PipedCake is 0.62 as wide as it is tall.
              final h = c.maxHeight < c.maxWidth / 0.62 ? c.maxHeight : c.maxWidth / 0.62;
              return Semantics(
                image: true,
                label: cake.title,
                child: Center(
                  child: PipedCake(runs: cake.runs, endTime: cake.endTime, tip: cake.tip, stand: cake.stand, height: h),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Plate(
          fig: '$fig',
          title: cake.title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(prettyDate(cake.date), style: TypeScale.caption),
              const SizedBox(height: 8),
              Row(
                children: [
                  SwirlRow(stars: cake.stars, size: 26),
                  const Spacer(),
                  Semantics(
                    label: 'Points ${cake.points}',
                    excludeSemantics: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('Points', style: TypeScale.caption.copyWith(color: Palette.ink)),
                        const SizedBox(width: 8),
                        Text('${cake.points}', style: TypeScale.hud),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
