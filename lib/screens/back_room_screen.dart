import 'package:flutter/material.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../data/store_scope.dart';
import '../routes.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import '../widgets/dotted.dart';
import '../widgets/wipe_dialog.dart';
import 'meta/meta_page.dart';
import 'meta/pegboard.dart';

/// The Back Room (GDD §6.13): a pegboard of hanging-tag toggles (Sound,
/// Music, Vibration, Calm motion) and links to Piping Lessons, the Privacy
/// Note and Wipe the Counter. Reached from the hub's apron hook.
class BackRoomScreen extends StatelessWidget {
  const BackRoomScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final systemCalm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return MetaPage(
      title: 'The Back Room',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Pegboard(
          children: [
            TagToggle(
              icon: 'sound',
              label: 'Sound',
              value: store.sound,
              onChanged: (v) {
                Audio.instance.soundOn = v;
                store.setSound(v);
              },
            ),
            TagToggle(
              icon: 'music',
              label: 'Music',
              value: store.music,
              onChanged: (v) {
                Audio.instance.musicOn = v;
                store.setMusic(v);
              },
            ),
            TagToggle(
              icon: 'vibration',
              label: 'Vibration',
              value: store.vibration,
              onChanged: (v) {
                Haptics.enabled = v;
                store.setVibration(v);
              },
            ),
            TagToggle(
              icon: 'calm',
              label: 'Calm motion',
              // The system's reduce-motion flag forces it on (GDD §6.13).
              value: systemCalm || store.calmMotion,
              onChanged: systemCalm ? null : store.setCalmMotion,
            ),
            if (systemCalm)
              Padding(
                padding: const EdgeInsets.only(left: 40, bottom: 8),
                child: Text('Your phone has asked for calm motion', maxLines: 2, style: TypeScale.caption),
              ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: DottedRule(color: Palette.inkSoft),
            ),
            PegLink(
              icon: 'lessons',
              label: 'Piping Lessons',
              onTap: () => Navigator.of(context).pushNamed(Routes.lessons),
            ),
            PegLink(
              icon: 'privacy',
              label: 'Privacy Note',
              onTap: () => Navigator.of(context).pushNamed(Routes.privacy),
            ),
            PegLink(
              icon: 'wipe',
              label: 'Wipe the Counter',
              iconColor: Palette.caramel,
              onTap: () async {
                final nav = Navigator.of(context);
                if (await showWipeDialog(context)) {
                  // Settings are kept; the bakery starts fresh at the Shop Front.
                  nav.pushNamedAndRemoveUntil(Routes.shop, (_) => false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
