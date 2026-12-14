import 'package:flutter/material.dart';

import '../../data/progress_store.dart';
import '../../data/ribbon_defs.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/icon_img.dart';
import '../flow/flow_util.dart';

/// Pieces shared by Order Up!, Cake Slumped and Closing Time (phase 5).

/// One "label ........ value" line of a results plate. Gold moments use an
/// ink label with a gold icon (never gold or caramel text on a plate).
class StatLine extends StatelessWidget {
  const StatLine(this.label, this.value, {super.key, this.icon, this.iconColor});
  final String label;
  final String value;
  final String? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label $value',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (icon != null) ...[IconImg(icon!, size: 20, color: iconColor), const SizedBox(width: 6)],
          Expanded(child: Text(label, maxLines: 2, style: TypeScale.body)),
          const SizedBox(width: 8),
          Text(value, style: TypeScale.hud),
        ],
      ),
    ),
  );
}

/// The label of one tips line (GDD §8 sources).
String tipLineLabel(TipLine l) => switch (l.source) {
  TipSource.swirls => countOf(l.count, 'swirl', 'swirls'),
  TipSource.golden => countOf(l.count, 'golden cherry', 'golden cherries'),
  TipSource.firstServe => 'First serve',
  TipSource.firstSpecialToday => 'First serve today',
  TipSource.rushCakes => countOf(l.count, 'cake', 'cakes'),
  TipSource.milestone => countOf(l.count, 'cake', 'cakes'),
};

/// "Tips +N" with the breakdown underneath (small, inkSoft on the plate).
class TipsBlock extends StatelessWidget {
  const TipsBlock({super.key, required this.report, this.lines});
  final ResultReport report;

  /// Lines to list; defaults to every line of [report].
  final List<TipLine>? lines;

  @override
  Widget build(BuildContext context) {
    final shown = lines ?? report.tipLines;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatLine('Tips', plusTips(report.tipsEarned), icon: 'tipjar', iconColor: Palette.gold),
        for (final l in shown)
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: Row(
              children: [
                Expanded(child: Text(tipLineLabel(l), maxLines: 2, style: TypeScale.caption)),
                Text(plusTips(l.tips), style: TypeScale.caption),
              ],
            ),
          ),
      ],
    );
  }
}

/// "New best!" in ink beside a gold mark.
class NewBestTag extends StatelessWidget {
  const NewBestTag({super.key});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: Palette.gold,
          shape: BoxShape.circle,
          border: Border.all(color: Palette.ink, width: 1.2),
        ),
      ),
      const SizedBox(width: 6),
      Text('New best!', style: TypeScale.heading.copyWith(fontSize: 18)),
    ],
  );
}

/// Newly earned ribbons, each with its ribbon art and name.
class NewRibbons extends StatelessWidget {
  const NewRibbons({super.key, required this.ids});
  final List<String> ids;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    children: [
      for (final id in ids)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/art/ribbon_${ribbonDef(id).colour}.png',
              height: 36,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const IconImg('ribbon', size: 28),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(ribbonDef(id).name, maxLines: 2, style: TypeScale.body.copyWith(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
    ],
  );
}

/// The bottom button bar: a primary button over a row of secondary ones.
class ResultButtons extends StatelessWidget {
  const ResultButtons({super.key, required this.primary, required this.secondary});
  final Widget primary;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        primary,
        if (secondary.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < secondary.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: secondary[i]),
              ],
            ],
          ),
        ],
      ],
    ),
  );
}
