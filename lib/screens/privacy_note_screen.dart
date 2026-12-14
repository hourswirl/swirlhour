import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/dotted.dart';
import 'meta/meta_page.dart';

/// One section of the Privacy Note: a heading and its lines.
class PrivacySection {
  const PrivacySection(this.heading, this.lines, {this.bullets = false});
  final String heading;
  final List<String> lines;
  final bool bullets;
}

/// The Privacy Note text, written for Swirl Hour (coverage brief:
/// game-make `IN_APP_PRIVACY.template.md`). It names no developer, company,
/// email, website, address or link, and says nothing about ads or
/// purchases. Public so tests can check every word.
const List<PrivacySection> privacyNote = [
  PrivacySection('Nothing leaves the bakery', [
    'Swirl Hour does not collect, store or share any personal information.',
    'There is no account and no sign-in. There is no analytics and no tracking. '
        'The game asks for no device permissions and works without the internet.',
  ]),
  PrivacySection('What stays on this phone', [
    'Your swirls and best points for each order',
    'Your tips and the Pantry items you own and use',
    'The cakes in the window (the piping you recorded)',
    "Your Today's Special candle streak and best",
    'Your Lunch Rush bests and milestones',
    "Your ribbons and the Baker's Notebook numbers",
    'Which piping hints and technique cards you have already seen',
    'Your choices for sound, music, vibration and calm motion',
  ], bullets: true),
  PrivacySection('Only here', ['All of it is saved on this phone only. None of it is ever sent anywhere.']),
  PrivacySection('Clearing it away', [
    'Back Room → Wipe the Counter clears all your progress: cakes, swirls, tips, Pantry items, window cakes, '
        "streaks, bests, ribbons, the Baker's Notebook and the hints and technique cards you have seen. "
        'It keeps your sound, music, vibration and calm motion choices.',
    "Clearing Swirl Hour's storage in your phone's app info, or uninstalling the game, removes everything.",
  ]),
  PrivacySection('Young bakers', [
    'Swirl Hour is not directed at children under 13, and it collects no data from anyone, of any age.',
  ]),
  PrivacySection('Questions', [
    "For questions or help, use the developer's contact details on Swirl Hour's Google Play listing.",
  ]),
];

/// Privacy Note (GDD §6.15): plain words on paper, one column.
class PrivacyNoteScreen extends StatelessWidget {
  const PrivacyNoteScreen({super.key});

  @override
  Widget build(BuildContext context) => MetaPage(
    title: 'Privacy Note',
    child: Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Center(
          child: ConstrainedBox(
            // Keep the measure readable on wide phones and tablets.
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < privacyNote.length; i++) ...[
                  if (i > 0) const SizedBox(height: 24),
                  _Section(privacyNote[i]),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.s);
  final PrivacySection s;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(header: true, child: Text(s.heading, style: TypeScale.heading)),
      const SizedBox(height: 4),
      const DottedRule(color: Palette.inkSoft),
      const SizedBox(height: 8),
      for (final line in s.lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: s.bullets
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // A small piped dot as the list mark (drawn, not a glyph).
                    Padding(
                      padding: const EdgeInsets.only(top: 9, right: 10),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(color: Palette.pinkDeep, shape: BoxShape.circle),
                      ),
                    ),
                    Expanded(child: Text(line, style: TypeScale.body)),
                  ],
                )
              : Text(line, style: TypeScale.body),
        ),
    ],
  );
}
