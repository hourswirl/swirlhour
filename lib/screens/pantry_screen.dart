import 'package:flutter/material.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../data/pantry_catalog.dart';
import '../data/progress_store.dart';
import '../data/store_scope.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/buttons.dart';
import '../widgets/icon_img.dart';
import 'meta/meta_page.dart';
import 'meta/pantry_preview.dart';
import 'meta/plate_dialog.dart';

/// The Pantry (GDD §6.11, §8): 18 cosmetics on shelves, by category tab.
/// Each item: preview, name, price in tips, and Buy / Equip / Equipped.
/// Items sit on the paper (not on plates) so the can't-afford line can be
/// caramel text, which is only allowed on paper.
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final cats = PantryCategory.values;
    final cat = cats[_tab];
    final items = [
      for (final i in pantryItems)
        if (i.category == cat) i,
    ];
    final calm = calmMotion(context);
    return MetaPage(
      title: 'The Pantry',
      trailing: _TipCount(store.tips),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MetaTabs(
            labels: [for (final c in cats) pantryTabNames[c]!],
            selected: _tab,
            onSelect: (i) => setState(() => _tab = i),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: calm ? Motion.calmTransition : Motion.transition,
              switchInCurve: Curves.easeOutCubic,
              child: ListView(
                key: ValueKey(cat),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  for (int r = 0; r < items.length; r += 2) ...[
                    if (r > 0) const SizedBox(height: 28),
                    _ShelfRow(items: items.sublist(r, (r + 2).clamp(0, items.length)), store: store),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "{n} tips" beside the title: a gold tip jar icon, ink figures.
class _TipCount extends StatelessWidget {
  const _TipCount(this.tips);
  final int tips;

  @override
  Widget build(BuildContext context) {
    final label = countOf(tips, 'tip', 'tips');
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const IconImg('tipjar', size: 26, color: Palette.gold),
          const SizedBox(width: 4),
          Text(label, style: TypeScale.hud),
        ],
      ),
    );
  }
}

/// Two items: their previews stand on one shelf plank, details below.
class _ShelfRow extends StatelessWidget {
  const _ShelfRow({required this.items, required this.store});
  final List<PantryItem> items;
  final ProgressStore store;

  @override
  Widget build(BuildContext context) {
    Widget pair(Widget Function(PantryItem) cell, {bool stretch = false}) => Row(
      crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.end,
      children: [
        for (int i = 0; i < 2; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(child: i < items.length ? cell(items[i]) : const SizedBox.shrink()),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pair(
          (it) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: PantryPreview(item: it),
          ),
        ),
        const ShelfPlank(),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: pair((it) => _ItemDetails(item: it, store: store), stretch: true),
        ),
      ],
    );
  }
}

class _ItemDetails extends StatelessWidget {
  const _ItemDetails({required this.item, required this.store});
  final PantryItem item;
  final ProgressStore store;

  @override
  Widget build(BuildContext context) {
    final owned = store.owned.contains(item.id);
    final equipped = store.equipped(item.category) == item.id;
    final short = item.price - store.tips;
    final canAfford = short <= 0;
    const strong = TextStyle(fontWeight: FontWeight.w800);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.name, maxLines: 2, style: TypeScale.body.merge(strong).copyWith(height: 1.2)),
        if (!owned) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const IconImg('tipjar', size: 18, color: Palette.gold),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  countOf(item.price, 'tip', 'tips'),
                  style: TypeScale.body.merge(strong).copyWith(color: canAfford ? Palette.ink : Palette.caramel),
                ),
              ),
            ],
          ),
          if (!canAfford)
            Text(
              short == 1 ? 'Need 1 more tip' : 'Need $short more tips',
              maxLines: 2,
              // Caramel only on paper, bold at 16 sp (DESIGN_LANGUAGE contrast).
              style: TypeScale.body.merge(strong).copyWith(color: Palette.caramel, height: 1.2),
            ),
        ],
        const Spacer(),
        const SizedBox(height: 10),
        // A container of its own, so the button is never merged into the
        // item's text for screen readers.
        Semantics(
          container: true,
          child: equipped
              ? const _EquippedMark()
              : owned
              ? InkButton(label: 'Equip', expand: true, onPressed: () => store.equip(item.id))
              : CherryButton(label: 'Buy', expand: true, onPressed: canAfford ? () => _buy(context) : null),
        ),
      ],
    );
  }

  Future<void> _buy(BuildContext context) async {
    final yes = await showPlateDialog<bool>(
      context,
      title: 'Buy ${item.name} for ${countOf(item.price, 'tip', 'tips')}?',
      actions: (c) => [
        InkButton(label: 'Not yet', expand: true, onPressed: () => Navigator.of(c).pop(false)),
        CherryButton(label: 'Yes', expand: true, onPressed: () => Navigator.of(c).pop(true)),
      ],
    );
    if (yes != true) return;
    if (await store.buy(item.id)) {
      Audio.instance.play(Sfx.buy);
      Haptics.neat();
    }
  }
}

/// The equipped state: a status, not a dead button.
class _EquippedMark extends StatelessWidget {
  const _EquippedMark();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Equipped',
    excludeSemantics: true,
    child: SizedBox(
      height: 56,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const IconImg('check', size: 24, color: Palette.mintDeep),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Equipped', style: TypeScale.button.copyWith(color: Palette.mintDeep)),
            ),
          ),
        ],
      ),
    ),
  );
}
