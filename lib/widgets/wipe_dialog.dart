import 'package:flutter/material.dart';

import '../audio/haptics.dart';
import '../data/store_scope.dart';
import '../screens/meta/plate_dialog.dart';
import 'buttons.dart';

/// Copy sheet: the reset dialog line, shown as a question title and a body.
const wipeQuestion = 'Wipe the counter?';
const wipeBody = "This clears every cake, swirl, tip, ribbon and window cake on this phone. It can't be undone.";

/// Wipe the Counter confirm dialog (GDD §6.16). **Keep Everything** is the
/// default (also the scrim tap and Android back); **Wipe It** calls
/// `store.wipe()`, which keeps the four settings. Returns true if wiped.
Future<bool> showWipeDialog(BuildContext context) async {
  final store = StoreScope.read(context);
  final wipe = await showPlateDialog<bool>(
    context,
    title: wipeQuestion,
    body: wipeBody,
    actions: (c) => [
      InkButton(label: 'Wipe It', danger: true, expand: true, onPressed: () => Navigator.of(c).pop(true)),
      CherryButton(label: 'Keep Everything', expand: true, onPressed: () => Navigator.of(c).pop(false)),
    ],
  );
  if (wipe != true) return false;
  Haptics.heavy();
  await store.wipe();
  return true;
}
