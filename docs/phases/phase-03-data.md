# Phase 03 — Progress and data

- **Status:** done (`ProgressStore` implemented against GDD §10; judge in
  `lib/data/ribbon_judge.dart`; book ranges/titles mirrored locally in
  `lib/data/campaign_index.dart` because `orders.dart` was still stubbed;
  `ResultReport` gained `tipLines`, `previousStreak`, `milestonesReached`,
  `newBestCakes`, `newBestPoints` (all defaulted); 68 tests in `test/data/`)
- **Depends on:** 1
- **Can run in parallel with:** 2, 7

## What
`ProgressStore` (all saved data, GDD §10), the Pantry catalog, ribbon
definitions and the judge that awards them, tips, Today's Special streak,
Lunch Rush bests/milestones, window records and the Baker's Notebook stats
(class `Tally`).

## Why now
Every screen reads or writes progress; results screens need `ResultReport`.

## Scope (build only this)
- `lib/data/progress_store.dart`: implement every method fixed in phase 1
  (API block in phase-01); `ChangeNotifier`; writes through
  `SharedPreferences` immediately; schema `v = 1`; tolerant JSON parsing
  (corrupt values fall back to defaults).
- Tips rules (GDD §8), first-serve bonus, unlocking (GDD §4, §5).
- Window (GDD §6.10): only campaign orders and Today's Special cakes with
  2+ swirls, never Lunch Rush; one entry per order (`order-<n>`) and per
  Special date (`special-<yyyy-mm-dd>`); a replay replaces its entry only
  if it scored more points and moves to the front; newest first, max 30,
  oldest dropped; each record saves `endTime`, `stand` and `tip` as
  equipped at the time. `ResultReport.addedToWindow` is true only when the
  window changed.
- Today's Special (GDD §5.1): `recordSpecial(day, r)` credits `day` (the
  date the run started, not "now"); streak +1 from the day before, else 1;
  `refreshStreak(today)` resets to 0 only when `lastServed` is more than
  one day before `today`, and never when `today` is earlier than
  `lastServed`; a serve on a date earlier than `lastServed` updates that
  day's best only. +15 tips on the first serve of each date.
- Lunch Rush (GDD §5.2): `recordRush` saves bests; milestones are paid once
  ever (`rush.milestones`); `ResultReport.milestones` lists only those paid
  now, while `RushSummary.milestones` lists every one reached this run (the
  Closing Time screen shows repeats as "reached"). A run ended by "Back to
  the Shop" is recorded the same way.
- Notebook counters (minutes piping from `RunResult.duration`).
- `lib/data/pantry_catalog.dart`: the 18 items (GDD §8); free items owned
  and equipped by default; `buy` fails without enough tips.
- `lib/data/ribbon_defs.dart`: 24 ribbons (GDD §9, already in the file)
  and the judge run inside every `record*` call and `buy`; returns newly
  earned ids in the report.
- `wipe()` clears everything except the four settings.
- Tests in `test/data/` with `SharedPreferences.setMockInitialValues`:
  tips per result type, unlock chain, window rules (2-swirl rule, no Rush
  cakes, replay replaces only on more points, cap 30, tip saved), streak
  across consecutive / skipped days / a clock moved back / a run that
  crosses midnight (credited to its start date), rush milestones paid
  once and repeats reported as reached, each ribbon condition, buy/equip,
  wipe keeps settings, reload round-trip.

## Out of scope
UI, engine internals (use `RunResult` values only).

## References
- docs/GDD.md §4, §5, §6.10, §8, §9, §10 · docs/phases/phase-01-setup.md (API)

## Verify
`flutter test test/data` green; `flutter analyze` clean.

## On completion
Set Status to done with notes; update docs/IMPLEMENTATION_PLAN.md.
