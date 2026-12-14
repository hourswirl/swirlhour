import 'package:flutter/material.dart';

import '../../theme/motion.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/plate.dart';

/// A dialog in the manual's style: one plate centred over a 45% paper scrim
/// (DESIGN_LANGUAGE "Dialog"), a title, optional body and the [actions]
/// (each pops the dialog with its own value; pass the primary last). Tapping the scrim or Android
/// back returns null, which callers treat as the safe choice.
Future<T?> showPlateDialog<T>(
  BuildContext context, {
  required String title,
  String? body,
  required List<Widget> Function(BuildContext dialogContext) actions,
}) {
  final calm = calmMotion(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: Palette.paper.withValues(alpha: 0.45),
    transitionDuration: calm ? Motion.calmTransition : Motion.transition,
    pageBuilder: (dialogContext, _, _) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                child: Plate(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(title, style: TypeScale.heading),
                      if (body != null) ...[const SizedBox(height: 8), Text(body, style: TypeScale.body)],
                      const SizedBox(height: 20),
                      // Full-width buttons, the safe/primary choice (last in [actions])
                      // on top, so long labels never wrap into a ragged pile.
                      for (final (i, a) in actions(dialogContext).reversed.indexed) ...[
                        if (i > 0) const SizedBox(height: 12),
                        a,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, anim, _, child) {
      final a = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      if (calm) return FadeTransition(opacity: a, child: child);
      return FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
      );
    },
  );
}
