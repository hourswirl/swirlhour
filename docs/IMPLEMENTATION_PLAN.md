# Swirl Hour — Implementation Plan

Builds `docs/GDD.md` with `docs/DESIGN_LANGUAGE.md` as the visual authority.
Simplest approach throughout: plain Flutter widgets plus `CustomPainter`s
driven by one `Ticker` on the piping screen (no Flame: one scrolling strip
and two inputs don't need a game engine).

**Content shape**: 46 composed orders in 4 Order Books (9 / 11 / 12 / 14),
plus two modes (Today's Special, Lunch Rush with 7 milestones). Why: each
book teaches one technique and needs room to ramp it; the long last book is
the climax; the modes give daily and score-chase reasons to return. The
sibling games use 40–75 levels in 4–6 chapters with different counts
(40, 42, 44, 50, 52, 54, 56, 60, 64, 70, 75); 46 is new, and none has a
clock-race mode.

**The engine phase must match `docs/prototype/pipe_sim.py`** and cross-check
against `docs/prototype/fixtures.json` (all 46 orders, the 2026-12-04
Special, Rush cakes and two scored plays).

**Shared API**: `docs/phases/phase-01-setup.md` "Public API (fixed)" lists
every shared class, method and route argument. Lines marked "to add in
phase N" are owned by that phase only.

**Package**: `com.sprinkleforge.frosting` (Dart package `swirl_hour`). Its
brand-plus-word shape matches some siblings (`com.floepost.posstore`,
`com.skipwell.stonebounce`); this was checked and accepted, since the
brand part is unique.

## Phases

| # | Phase | Summary | Depends on |
|---|---|---|---|
| 1 | Setup and shell | Flutter project, Android config, `pubspec.yaml` (all dependencies and asset folders), font, theme tokens, routes + args, every shared file with its final public API (stubs), placeholder screens | none |
| 2 | Engine | RNG, composer, seed table, scorer, points, live run state machine, Lunch Rush clock, orders data, tests incl. fixtures for all 46 + scored plays + perfect pipe of all 46 | 1 |
| 3 | Progress and data | Progress store, Pantry catalog, ribbon definitions + judge, Today's Special streak and date rules, tips, window rules, Baker's Notebook stats; tests | 1 |
| 4 | Piping screen + Piping Lessons | The gameplay screen: cake painter, thumb pads, bags, HUD, Sugar Rush, slump, coach, Whisk Break, Lunch Rush clock UI, run controller saving results; the shared frosting renderer; Piping Lessons (needs the pads and painter) | 1, 2, 3 |
| 5 | Flow screens | Splash, Shop Front, Order Books, Order Card (+ technique plates, Special/Rush variants), Order Up!, Cake Slumped / Order Refused, Closing Time | 1, 2, 3 |
| 6 | Meta screens | The Window, The Pantry, Ribbons + Baker's Notebook, The Back Room, Privacy Note, Wipe the Counter | 1, 2, 3 |
| 7 | Art, sound, icon | `tool/make_art.py`, `tool/make_sfx.py`, `tool/make_store_art.py`, assets, launcher icons, contact sheet, four new `Sfx` values | 1 |
| 8 | Wiring and motion | Art and sound wired into every screen, music, haptics, cosmetics applied, motion rules, calm motion | 4, 5, 6, 7 |
| 9 | Tests and fixes | Whole-app flow tests, web preview played, polish | 8 |

```mermaid
flowchart LR
  P1[1 Setup] --> P2[2 Engine]
  P1 --> P3[3 Data]
  P1 --> P7[7 Art & sound]
  P2 --> P4[4 Piping + Lessons]
  P3 --> P4
  P2 --> P5[5 Flow screens]
  P3 --> P5
  P2 --> P6[6 Meta screens]
  P3 --> P6
  P4 --> P8[8 Wiring & motion]
  P5 --> P8
  P6 --> P8
  P7 --> P8
  P8 --> P9[9 Tests & fixes]
```

Waves: **A** = 2, 3, 7 (parallel) → **B** = 4 (piping + Piping Lessons),
5, 6 (parallel) → **C** = 8 → **D** = 9.

## Code map (owner phase; who else may edit)

| File | Owner | Later edits allowed |
|---|---|---|
| `lib/main.dart`, `lib/app.dart` | 1 | 8 (transitions, audio init) |
| `pubspec.yaml` (all dependencies, asset folders, fonts) | 1 | 7 (only its `flutter_launcher_icons` block, already present) |
| `lib/routes.dart` (route names + argument classes) | 1 | none |
| `lib/theme/palette.dart`, `lib/theme/type.dart`, `lib/theme/theme.dart` | 1 | none |
| `lib/theme/motion.dart` (`calmMotion()`, `Motion` tokens) | 1 | 8 (new tokens only) |
| `lib/widgets/plate.dart`, `lib/widgets/buttons.dart`, `lib/widgets/swirls.dart`, `lib/widgets/dotted.dart`, `lib/widgets/icon_img.dart` | 1 | 8 (motion polish only) |
| `lib/widgets/frosting_painter.dart` (shared cake/frosting renderer, API fixed in 1) | 4 | 8 |
| `lib/engine/*.dart` (incl. the phase-2 API additions) | 2 | none |
| `lib/data/*.dart` | 3 | none |
| `lib/audio/sfx.dart`, `lib/audio/haptics.dart` (API fixed in 1) | 1 (stub) → 8 (real) | 7 (appends 4 `Sfx` values only) |
| `lib/screens/piping/*.dart` (incl. `thumb_pads.dart`, `whisk_break.dart`), `lib/game/run_controller.dart`, `lib/screens/piping_lessons_screen.dart` | 4 | 8 |
| `lib/screens/splash_screen.dart`, `shop_front_screen.dart`, `order_books_screen.dart`, `order_card_screen.dart`, `results/*.dart` | 5 | 8 |
| `lib/screens/window_screen.dart`, `lib/screens/pantry_screen.dart`, `lib/screens/ribbons_screen.dart`, `lib/screens/back_room_screen.dart`, `lib/screens/privacy_note_screen.dart`, `lib/widgets/wipe_dialog.dart` | 6 | 8 |
| `tool/*`, `assets/art/*`, `assets/sfx/*`, `assets/icon/*` | 7 | none |
| `test/engine/*` | 2 · `test/data/*` 3 · `test/screens/*` 4/5/6 (own files) · `test/flow/*` 9 | |
| `docs/prototype/*` (rules authority with the GDD) | 1 | 2 (only to fix a proven mismatch, then re-export) |

Per-visit state (memory only): the current `PipingRun`, the Lunch Rush
session, ambient animation state. Saved state: `GDD §10` only, through
`ProgressStore`.

## Status

| Phase | Status | Notes |
|---|---|---|
| 1 | done | Shell, theme, routes, final APIs, placeholder screens; Baloo 2 static instances (400/600/800) cut from the variable font; analyze shows only expected stub warnings. After the plan review: renamed to Swirl Hour (`swirl_hour`), rating renamed to swirls, Lunch Rush; API block added to phase-01; prototype re-measured with the seed table |
| 2 | done | Engine matches pipe_sim.py: all 46 orders, the 2026-12-04 Special, Rush k=0/10/25 and both scored plays (offline and live `PipingRun`) equal fixtures.json; `flutter test --platform chrome` cannot load any suite on this machine (even a 1-line test), so web arithmetic was proven by compiling the fixture checks with dart2js and running them in Node: 1731 checks, 0 failures. Shared grading core in `lib/engine/grading.dart`; additions: `rushSeed`, `playRecording`, `historyOf`, `PipingRun.events/slumpTime/sugarRushCarry`. 36 tests in test/engine. No prototype deviation |
| 3 | done | ProgressStore (§10, tolerant JSON, writes at once, `v`=1), ribbon judge `judgeRibbons` (pure, lib/data/ribbon_judge.dart), local campaign index (book ranges + titles, mirrors orders.dart), ResultReport with tips breakdown (`TipLine`), streak before/after, milestones paid vs reached, Rush best cakes/points; 68 tests in test/data incl. reload round-trip and wipe |
| 4 | done | Piping screen + RunController (lib/game), ThumbPads (lib/widgets/thumb_pads.dart), frosting painter, HUD, Whisk Break + countdown, coach, Lunch Rush clock and hand-off, Piping Lessons; 8 widget tests |
| 5 | done | Splash, Shop Front storefront hub, Order Books, Order Card (+ technique plates, Special, Rush), Order Up!, Cake Slumped / Order Refused, Closing Time; checked at 360x640 and 430x932 |
| 6 | done | The Window, Pantry, Ribbons + Baker's Notebook, Back Room, Privacy Note, Wipe the Counter; 35 widget tests |
| 7 | done | 60 PNGs in assets/art (incl. slice icons, slumped_cake, icon_check), 26 WAVs in assets/sfx, launcher icons generated; game renamed Swirl Hour (logo says "Swirl Hour"); contact sheet in tool/out/ |
| 8 | done | Real audio (one-shot pool, gapless pipe-bed switch, music loops, live Sound/Music settings, background pause via AppLifecycleListener, never throws) and haptics; orderUp/unlock wired, every Sfx used and its wav checked by a test; motion polish (hub ambient + press squash, Order Up! slide/turn, Closing sign flip, splash nozzle path, Fig. A–D, fade+rise transitions, sliding tabs, tag swing, Window peek); bag swap lands on the bell; calm-motion lock note; no permissions beyond debug-only INTERNET; web release build compiles |
| 9 | done | Manual phone testing is done by the user with the APK. 81 new tests in test/flow (whole-app flows incl. coach + real pads, slump → Try Again, Special and Lunch Rush unlocks, Pantry, ribbons seen, Back Room, Wipe, reload from prefs, Android back on every screen; copy scan of every screen + lib/ string literals; overflow at 360x640 and 430x932, fresh and rich; web reload on any route). Fixes: Order Books lazy list never scrolled to a far next order; web reload on a route URL crashed (null args) or stacked a dead splash; Order Up! new-ribbon chips and Baker's Notebook rows overflowed at 360 wide. 267 tests, analyze clean. No engine/data change |

Launch Stage 1–2 (2026-12-05): bug hunt (`docs/BUG_HUNT_REPORT.md`: shop music after a run, Lunch Rush Neat marks in the Notebook, per-frame `piped` rebuild, Privacy Note wipe/saved-data text) and compliance audit (`docs/COMPLIANCE.md`, all 14 NO). 268 tests, analyze clean. No rule change; fixtures unchanged.

Launch Stage 7 (docs): `docs/GDD.md`, `docs/README.md` and `docs/DESIGN_LANGUAGE.md` brought in line with the built game (code unchanged); the redrawn feature graphic re-checked in `docs/COMPLIANCE.md`.
