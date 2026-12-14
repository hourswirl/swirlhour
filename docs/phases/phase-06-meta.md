# Phase 06 — Meta screens

- **Status:** done (6 meta screens + wipe dialog; helpers in `lib/screens/meta/`; tests in `test/screens/meta_screens_test.dart`, analyze clean, full `flutter test` green)
- **Depends on:** 1, 2, 3
- **Can run in parallel with:** 4, 5

## What
The Window, The Pantry, Ribbons + Baker's Notebook, The Back Room, Privacy
Note, Wipe the Counter. (Piping Lessons moved to phase 4, which builds the
thumb pads and the frosting painter it needs.)

## Why now
The reasons to come back and the required settings/privacy/reset screens.

## Scope (build only this)
- `lib/screens/window_screen.dart` (§6.10: shelf grid + full view with
  swipe; each cake drawn with its saved `tip` and `stand`),
  `lib/screens/pantry_screen.dart` (§6.11, buy confirm, can't-afford state
  in caramel on paper only, previews of tips/stands/sprinkles/awnings),
  `lib/screens/ribbons_screen.dart` (§6.12, tabs "Ribbons" and "Baker's
  Notebook"), `lib/screens/back_room_screen.dart` (§6.13 hanging-tag
  toggles reading "ON"/"OFF"; the Piping Lessons tag just opens
  `Routes.lessons`), `lib/screens/privacy_note_screen.dart` (§6.15, text
  from `templates/IN_APP_PRIVACY.template.md` written for this game: no
  developer name, company, email, website, address, URL; no ads/purchases
  mention), `lib/widgets/wipe_dialog.dart` (§6.16).
- Widget tests in `test/screens/meta_test.dart`: buy/equip, can't afford,
  toggles persist, wipe dialog default keeps data, privacy text has no
  "http", "@" or "ads", no screen shows the word "Tally".

## Out of scope
Hub, piping, results, Piping Lessons.

## References
- docs/GDD.md §6.10–§6.13, §6.15, §6.16, §8, §9 · docs/DESIGN_LANGUAGE.md ·
  docs/phases/phase-01-setup.md (API)

## Verify
`flutter test test/screens/meta_test.dart` green; analyze clean.

## On completion
Set Status to done with notes; update docs/IMPLEMENTATION_PLAN.md.
