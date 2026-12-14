# Phase 08 — Wiring and motion

- **Status:** done. Real audio (`lib/audio/sfx.dart`: 8-player low-latency
  one-shot pool, one looping player per pipe bed started before the old one
  pauses, one looping music player, `mixWithOthers` focus, lifecycle pause
  via `AppLifecycleListener`, every call guarded) and haptics
  (`HapticFeedback`, gated by Vibration); settings loaded in `main.dart`
  and applied live. `orderUp` and `unlock` wired (Order Up!; unlock on the
  first serve of order 5, 9, 20, 32). Motion: hub 12 s ambient (awning
  sway 3 s, steam curls, 6 s cake turn) in `RepaintBoundary`s and press
  squash on hub regions; Order Up! slide + turntable turn then swirls;
  Closing Time OPEN -> CLOSED sign flip with a settle swing; splash
  nozzle on a looping cursive path + image precache; Fig. A-D thumb
  squash and Fig. D bag crossover; fade + 6% rise route transition
  (`ManualPageRoute`, calm: 150 ms fade); sliding `MetaTabs` cloth;
  steady damped tag swing; Window full view peek + edge arrows. Fixes: bag
  swap now lands on the bell (`bagSwapAt` window b-0.6..b, test in
  `test/game/bag_swap_test.dart`); `PipedButton` Semantics container;
  Back Room "Your phone has asked for calm motion". Cosmetics checked:
  tip (strip, results, window, hub), stand (results, window, hub),
  sprinkles (Neat bursts, Sugar Rush border), awning (hub). Verify:
  analyze clean, full `flutter test` green (186), web release build
  compiles. Manifest check: `audioplayers_android` 5.3.0 declares no
  `<uses-permission>`; the debug merged manifest has
  `android.permission.INTERNET` (debug-only template manifest) and
  `com.sprinkleforge.frosting.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`,
  the app-private signature permission AndroidX Core adds to every app
  (not from audioplayers, no user prompt, no data access); left in place,
  since removing it breaks `ContextCompat.registerReceiver` on API < 33.
  Phase 9 / launch should note it in the permissions audit.
- **Depends on:** 4, 5, 6, 7
- **Can run in parallel with:** none

## What
Real audio and haptics, art everywhere, cosmetics applied, motion rules and
calm motion, final transitions.

## Scope (build only this)
- `lib/audio/sfx.dart` real implementation with `audioplayers` (already in
  `pubspec.yaml` from phase 1; low-latency player pool for one-shots,
  looping players for the pipe loops and music), respecting Sound/Music
  settings; `Audio.disabled` for tests.
- `lib/audio/haptics.dart` with `HapticFeedback`, respecting Vibration.
- Equipped cosmetics applied: tip style in piping + results (window cakes
  keep their saved tip), stand on results/window, sprinkles in Neat bursts
  and Sugar Rush border, awning on the Shop Front.
- Motion table from DESIGN_LANGUAGE on every screen; calm motion behaviour
  (incl. the Lunch Rush clock's last 5 s as a colour change only);
  `RepaintBoundary` around animated layers; precache splash images on web.
- Music: shop loop on hub/books/meta, rush loop in Lunch Rush, silent in
  campaign runs except pipe loops and sfx.

## Out of scope
New features or screens. `pubspec.yaml` (phase 1 owns it).

## References
- docs/DESIGN_LANGUAGE.md (motion, sound) · docs/GDD.md

## Verify
- analyze clean; all tests green; web preview has sound, motion and
  cosmetics.
- **No permissions from audioplayers.** Run `flutter build apk --debug`,
  then open the merged manifest it wrote (find `AndroidManifest.xml` under
  `build/app/intermediates/merged_manifest*/debug/`). The only
  `<uses-permission>` allowed there is `android.permission.INTERNET`, which
  comes from the template's `android/app/src/debug/AndroidManifest.xml`
  (debug only, for hot reload) and is not in release. Also open the
  `audioplayers_android` plugin's own `src/main/AndroidManifest.xml` in the
  pub cache and confirm it declares no `<uses-permission>`. If either
  shows another permission, remove it with `tools:node="remove"` in
  `android/app/src/main/AndroidManifest.xml`.

## On completion
Set Status to done with notes; update docs/IMPLEMENTATION_PLAN.md.
