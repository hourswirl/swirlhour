import 'package:flutter/material.dart';

import '../data/progress_store.dart';
import '../data/ribbon_defs.dart';
import '../data/store_scope.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/dotted.dart';
import '../widgets/icon_img.dart';
import '../widgets/plate.dart';
import 'meta/meta_page.dart';

/// Ribbons (GDD §6.12, §9): two tabs, **Ribbons** (24 ribbons pinned on the
/// paper: earned in colour with name and line, unearned as a dotted outline
/// with the line) and **Baker's Notebook** (the lifetime stats). Opening the
/// screen marks every ribbon as seen; the ones that were new carry a "new" tag
/// for this visit.
class RibbonsScreen extends StatefulWidget {
  const RibbonsScreen({super.key});

  @override
  State<RibbonsScreen> createState() => _RibbonsScreenState();
}

class _RibbonsScreenState extends State<RibbonsScreen> {
  int _tab = 0;
  Set<String>? _fresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fresh != null) return;
    final store = StoreScope.read(context);
    final earned = store.ribbons.toList(); // in the order they were earned
    _fresh = earned.skip(earned.length - store.unseenRibbons).toSet();
    if (store.unseenRibbons > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.markRibbonsSeen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final calm = calmMotion(context);
    final got = store.ribbons.length;
    return MetaPage(
      title: 'Ribbons',
      trailing: Semantics(
        label: '$got of 24 ribbons',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const IconImg('ribbon', size: 26, color: Palette.ink),
            const SizedBox(width: 4),
            Text('$got/24', style: TypeScale.hud),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MetaTabs(
            labels: const ['Ribbons', "Baker's Notebook"],
            selected: _tab,
            onSelect: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: calm ? Motion.calmTransition : Motion.transition,
              child: _tab == 0
                  ? _RibbonBoard(key: const ValueKey('ribbons'), earned: store.ribbons, fresh: _fresh!)
                  : _Notebook(key: const ValueKey('notebook'), store: store),
            ),
          ),
        ],
      ),
    );
  }
}

class _RibbonBoard extends StatelessWidget {
  const _RibbonBoard({super.key, required this.earned, required this.fresh});
  final Set<String> earned;
  final Set<String> fresh;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
    children: [
      for (int r = 0; r < ribbonDefs.length; r += 2) ...[
        if (r > 0) const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = r; i < r + 2; i++) ...[
              if (i > r) const SizedBox(width: 16),
              Expanded(
                child: i < ribbonDefs.length
                    ? _RibbonCell(
                        def: ribbonDefs[i],
                        earned: earned.contains(ribbonDefs[i].id),
                        fresh: fresh.contains(ribbonDefs[i].id),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ],
    ],
  );
}

class _RibbonCell extends StatelessWidget {
  const _RibbonCell({required this.def, required this.earned, required this.fresh});
  final RibbonDef def;
  final bool earned;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    const w = 40.0, h = 56.0;
    final badge = earned
        ? Image.asset(
            'assets/art/ribbon_${def.colour}.png',
            width: w,
            height: h,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox(width: w, height: h),
          )
        : const SizedBox(
            width: w,
            height: h,
            child: DottedBox(radius: 10, color: Palette.inkSoft, child: SizedBox.expand()),
          );
    return Semantics(
      container: true,
      label: earned ? '${def.name}, earned. ${def.description}' : 'Not yet earned. ${def.description}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          badge,
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (earned)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: def.name),
                        if (fresh)
                          TextSpan(
                            text: '  new',
                            style: TypeScale.caption.copyWith(color: Palette.pinkDeep, fontWeight: FontWeight.w800),
                          ),
                      ],
                    ),
                    style: TypeScale.body.copyWith(fontWeight: FontWeight.w800, height: 1.2),
                  ),
                Text(
                  def.description,
                  style: TypeScale.caption.copyWith(color: earned ? Palette.ink : Palette.inkSoft, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The Baker's Notebook (GDD §9). In code the numbers are `Tally`; that
/// word never shows on screen.
class _Notebook extends StatelessWidget {
  const _Notebook({super.key, required this.store});
  final ProgressStore store;

  @override
  Widget build(BuildContext context) {
    final t = store.tally;
    final rush = store.rush;
    final rows = <(String, String)>[
      ('Cakes served', '${t.cakesServed}'),
      ('Swirls', '${store.totalStars} / 138'),
      ('Neat marks', '${t.neatMarks}'),
      ('Golden cherries', '${t.goldenCherries}'),
      ('Longest flow', '${t.longestFlow}'),
      ('Sugar Rushes', '${t.sugarRushes}'),
      (
        'Lunch Rush best',
        rush.bestCakes == 0 && rush.bestPoints == 0
            ? countOf(0, 'cake', 'cakes')
            : '${countOf(rush.bestCakes, 'cake', 'cakes')} · ${rush.bestPoints}',
      ),
      ('Longest streak', countOf(t.longestStreak, 'candle', 'candles')),
      ('Tips earned', '${t.tipsEarned}'),
      ('Minutes piping', '${t.minutesPiping}'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Plate(
          fig: '1',
          title: "Baker's Notebook",
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < rows.length; i++) ...[
                if (i > 0) const DottedRule(color: Palette.inkSoft),
                Semantics(
                  label: '${rows[i].$1}: ${rows[i].$2}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(child: Text(rows[i].$1, style: TypeScale.body)),
                        const SizedBox(width: 12),
                        Flexible(child: Text(rows[i].$2, textAlign: TextAlign.end, style: TypeScale.hud)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
