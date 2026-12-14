# Swirl Hour

A two-thumb cake piping rush: a tall cake scrolls past two piping bags;
recreate the customer's sketch in pink, mint and cream before the cake runs out.

- Package: `com.sprinkleforge.frosting` · Dart package: `swirl_hour` · version 1.0.0+1
- Flutter: 3.47.9 (stable) — CI pins this version.
- Android: `targetSdk` 36, `minSdk` 24 (Flutter 3.47.9 defaults, read from
  `flutter.targetSdkVersion` / `flutter.minSdkVersion`); app label "Swirl Hour".
- Dependencies: `shared_preferences`, `audioplayers` (dev: `flutter_lints`,
  `flutter_launcher_icons`). Font: Baloo 2 (bundled, OFL).

## Design pillars
1. The thumbs never lie: fair, instant input with forgiving edges.
2. Every cake is a keepsake: what you piped is what you keep.
3. Rush, then relief: a timed run, then a warm reveal.
4. One new technique per Order Book.

## Docs
- [GDD.md](GDD.md) — the game: rules, every screen, saved data, copy sheet
- [DESIGN_LANGUAGE.md](DESIGN_LANGUAGE.md) — visual authority: palette, type, motion, art, sound, icon
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) — phases, code ownership, status
- [phases/](phases/) — one brief per phase (`phase-01-setup.md` … `phase-09-tests.md`, with the fixed public API in phase 1) and [api-notes.md](phases/api-notes.md) (how screens call the engine and the store)
- [BUG_HUNT_REPORT.md](BUG_HUNT_REPORT.md) — launch Stage 1 bug hunt: fixes, open items, verification
- [COMPLIANCE.md](COMPLIANCE.md) — Play's 14 content questions, all NO, with evidence
- [PRIVACY_POLICY.md](PRIVACY_POLICY.md) — store privacy policy
- [TERMS_OF_SERVICE.md](TERMS_OF_SERVICE.md) — terms and conditions
- [CI.md](CI.md) — signed AAB/APK build on GitHub Actions (`.github/workflows/android-release.yml`, keystore scripts in `scripts/`)
- [prototype/](prototype/) — `pipe_sim.py` (rules, seed table, measurements), `fixtures.json` (all 46 orders, a Special, Rush cakes, scored plays), `results.txt`
- [../PRODUCT.md](../PRODUCT.md) — product truth
- `../store/` — store listing (`STORE_LISTING.md`), `icon-512.png`, `feature-graphic.png`, screenshots

## Code map (`lib/`)
- `main.dart` — registers the Baloo 2 licence, locks portrait, loads the `ProgressStore`, applies the sound/music/vibration settings, starts audio, runs the app; `app.dart` — `SwirlHourApp`, route table, `ManualPageRoute` (fade + rise transition)
- `routes.dart` — route names and argument classes (`BooksArgs`, `OrderCardArgs`, `PipeArgs`, `OrderUpArgs`, `SlumpedArgs`, `ClosingArgs`)
- `engine/` — pure-Dart rules, no Flutter:
  `rules.dart` (constants), `rng.dart` (mulberry32, `imul32`), `composer.dart`,
  `model.dart` (`Mark`, `CakeSpec`, `RunResult`, `RushSummary` incl. `neat`),
  `grading.dart` (grade windows, points, flow, Sugar Rush), `run.dart` (live `PipingRun`),
  `scorer.dart` (offline scoring), `rush.dart` (`RushSession`, the Lunch Rush clock),
  `orders.dart` (books, titles, customers, per-book portraits, dials, seeds)
- `data/` — `progress_store.dart` (every saved value, tips, window, streak, Notebook),
  `pantry_catalog.dart`, `ribbon_defs.dart`, `ribbon_judge.dart`, `campaign_index.dart`, `store_scope.dart`
- `game/` — `run_controller.dart` (one Ticker drives the run, coach, Whisk Break, Lunch Rush hand-off, saving);
  `strip_source.dart` (what the cake painter reads)
- `screens/` — `splash_screen.dart`, `shop_front_screen.dart`, `order_books_screen.dart`,
  `order_card_screen.dart`, `window_screen.dart`, `pantry_screen.dart`, `ribbons_screen.dart`,
  `back_room_screen.dart`, `piping_lessons_screen.dart`, `privacy_note_screen.dart`
  - `screens/piping/` — `piping_screen.dart`, `cake_strip.dart` (cake, bags, pad hints), `hud.dart`, `whisk_break.dart`
  - `screens/results/` — `order_up_screen.dart`, `cake_slumped_screen.dart`, `closing_time_screen.dart`, `result_parts.dart`
  - `screens/flow/` — `technique_plate.dart` (Fig. A–D), `flow_util.dart` (counts, `popToOrPush`, `goShop`)
  - `screens/meta/` — `meta_page.dart` (frame, cloth tabs, shelf), `pegboard.dart`, `plate_dialog.dart`, `pantry_preview.dart`, `window_full_view.dart`
- `widgets/` — `frosting_painter.dart` (frosting, tips, sketch, cake on stand), `thumb_pads.dart`,
  `buttons.dart`, `plate.dart`, `swirls.dart`, `dotted.dart`, `icon_img.dart`, `wipe_dialog.dart`
- `theme/` — `palette.dart`, `type.dart`, `theme.dart`, `motion.dart` (`calmMotion()`, `Motion` tokens)
- `audio/` — `sfx.dart` (`Audio`, `Sfx`, pipe beds, music), `haptics.dart`

Outside `lib/`: `tool/` (art, sound and icon generators: `make_art.py`,
`make_sfx.py`, `make_store_art.py`; source of every asset), `assets/`
(`art/` 60 PNGs, `sfx/` 26 WAVs, `icon/`, `fonts/`), `web/` (icons are the
game icon), `test/` (engine, data, screens, flow, game, audio; 268 tests).
