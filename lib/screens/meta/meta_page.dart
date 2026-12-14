import 'package:flutter/material.dart';

import '../../audio/haptics.dart';
import '../../audio/sfx.dart';
import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';

/// "1 tip" / "{n} tips" (copy sheet: singular at 1).
String countOf(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';

/// Tap feedback for the custom tap targets on the meta screens (tabs,
/// tags, shelf cakes). Buttons from `buttons.dart` already do this.
void metaTap() {
  Audio.instance.play(Sfx.uiTap);
  Haptics.tap();
}

/// The shared frame of the meta screens: buttercream paper, a back arrow and
/// the screen title on one line, an optional trailing widget, then [child].
class MetaPage extends StatelessWidget {
  const MetaPage({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.paper,
    body: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/art/paper_bg.png',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
        SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 20, 4),
                child: Row(
                  children: [
                    const BackArrow(),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Semantics(header: true, child: Text(title, style: TypeScale.title, maxLines: 2)),
                    ),
                    if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A row of cloth tabs along the top of a screen (Pantry, Ribbons).
/// The chosen tab sits on a paperDeep cloth with an ink underline; the
/// others are plain ink-soft labels on paper. Labels wrap to two lines; one
/// shared size is picked so the longest word of any label fits its tab, so
/// the tabs never mix sizes.
class MetaTabs extends StatelessWidget {
  const MetaTabs({super.key, required this.labels, required this.selected, required this.onSelect});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  static const _gap = 6.0, _pad = 6.0, _size = 16.0, _minSize = 12.0;

  static TextStyle _style(double size, bool on) => TypeScale.body.copyWith(
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: 1.1,
    color: on ? Palette.ink : Palette.inkSoft,
  );

  double _fitSize(BuildContext context, double tabWidth) {
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final l in labels) {
      for (final word in l.split(' ')) {
        final tp = TextPainter(
          text: TextSpan(text: word, style: _style(_size, true)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (tp.width > widest) widest = tp.width;
        tp.dispose();
      }
    }
    final room = tabWidth - _pad * 2 - 4; // a little slack for rounding
    if (widest <= room || widest == 0) return _size;
    return (_size * room / widest).clamp(_minSize, _size);
  }

  @override
  Widget build(BuildContext context) {
    final calm = calmMotion(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        builder: (context, c) {
          final tabWidth = (c.maxWidth - _gap * (labels.length - 1)) / labels.length;
          final size = _fitSize(context, tabWidth);
          // One cloth slides under the chosen tab (calm motion: it jumps).
          final cloth = AnimatedPositioned(
            duration: calm ? Duration.zero : Motion.transition,
            curve: Curves.easeOutBack,
            left: selected * (tabWidth + _gap),
            width: tabWidth,
            top: 0,
            bottom: 0,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Palette.paperDeep,
                borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                border: Border(bottom: BorderSide(color: Palette.ink, width: 3)),
              ),
            ),
          );
          return Stack(
            children: [
              cloth,
              Row(
                children: [
                  for (int i = 0; i < labels.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    Expanded(
                      child: Semantics(
                        container: true,
                        button: true,
                        selected: i == selected,
                        label: labels[i],
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: i == selected
                              ? null
                              : () {
                                  metaTap();
                                  onSelect(i);
                                },
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 52),
                            padding: const EdgeInsets.fromLTRB(_pad, 6, _pad, 9),
                            alignment: Alignment.center,
                            child: AnimatedDefaultTextStyle(
                              duration: calm ? Duration.zero : Motion.release,
                              style: _style(size, i == selected),
                              child: Text(
                                labels[i],
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A board-wood shelf plank (the shelf art, or a drawn plank if it's missing).
class ShelfPlank extends StatelessWidget {
  const ShelfPlank({super.key, this.height = 16});
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: Image.asset(
      'assets/art/shelf.png',
      fit: BoxFit.fill,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.board,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: Palette.ink, width: 1.5),
        ),
      ),
    ),
  );
}

/// "4 Dec 2026" from "2026-12-04" (the saved yyyy-mm-dd).
String prettyDate(String ymd) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final p = ymd.split('-');
  if (p.length != 3) return ymd;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null || m < 1 || m > 12) return ymd;
  return '$d ${months[m - 1]} $y';
}
