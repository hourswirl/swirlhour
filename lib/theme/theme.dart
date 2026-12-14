import 'package:flutter/material.dart';

import 'palette.dart';
import 'type.dart';

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: TypeScale.family,
    scaffoldBackgroundColor: Palette.paper,
    colorScheme: const ColorScheme.light(
      primary: Palette.cherry,
      onPrimary: Palette.cream,
      secondary: Palette.mintDeep,
      onSecondary: Palette.cream,
      surface: Palette.paper,
      onSurface: Palette.ink,
      error: Palette.caramel,
      onError: Palette.cream,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Palette.ink, displayColor: Palette.ink, fontFamily: TypeScale.family),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Palette.ink,
      selectionColor: Color(0x66EE6F98),
      selectionHandleColor: Palette.pinkDeep,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(Palette.inkSoft.withValues(alpha: 0.5)),
      radius: const Radius.circular(4),
      thickness: const WidgetStatePropertyAll(4),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
    }),
  );
}
