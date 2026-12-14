# Bug Hunt Report — Swirl Hour — 2026-12-05

## Summary
Healthy. The baseline was clean (`flutter analyze` no issues, 267 tests
green); phase 9 had already covered whole-app flows, overflow at 360×640
and 430×932, copy scans, web reload and Android back on every screen. This
pass read the engine, run controller, piping screen, pads, audio, store and
every flow screen against the GDD and found no crash, lost-progress or
wrong-win/lose bug. It fixed one audio flow mismatch, one Notebook counting
gap, one per-frame performance issue and two Privacy Note accuracy gaps.
Engine rules are unchanged: all fixture tests (46 orders, the 2026-12-04
Special, Rush cakes, both scored plays, offline and live) still pass.

Name check (2026-12-05): Google Play search for "Swirl Hour" and a web
search show no app or game with that name. The nearest Play games
("Icing On The Cake", "Perfect Cream", "Cake Rush") are drag-to-decorate
or unrelated; none is a two-thumb, scrolling, colour-chord piping rush, so
nothing recreates an existing game.

## Fixed
| Issue | Severity | Location | Fix |
|---|---|---|---|
| After a campaign or Special run the game stayed silent on Order Books and the Order Card (Order Up → Back to the Books / Next Order / Android back, Cake Slumped → Order Card). The run screen sets music to silent and only the Shop Front restarted the shop loop, but phase 8 says "shop loop on hub/books/meta". | medium | `lib/screens/flow/flow_util.dart` `popToOrPush`, `lib/screens/results/order_up_screen.dart` `_next` | Every result-screen exit to Books / Order Card / Shop Front now starts the shop loop (a popped-back-to screen is not rebuilt, so it could not start it itself). |
| Lunch Rush Neat marks never reached the Baker's Notebook "Neat marks" stat (only orders and Specials counted), though cakes, cherries, Sugar Rushes and minutes from Rush did. | medium | `lib/engine/model.dart` (`RushSummary.neat`, default 0), `lib/engine/rush.dart` `summary`, `lib/game/run_controller.dart`, `lib/data/progress_store.dart` `recordRush` | Rush sums the Neat marks of every counted cake and the store adds them. New test in `test/data/progress_store_test.dart`. No rule or fixture change. |
| `PipingRun.piped` rescanned the whole 120 Hz history (up to ~5,500 samples) and rebuilt the run list on every frame, from the cake painter (checklist: no heavy work in per-frame paths). | low | `lib/engine/run.dart` | The run-length list is built as samples are recorded; `piped` copies at most ~120 runs. Output is identical (fixture live-run tests compare every run). |
| Privacy Note said Wipe the Counter clears "your cakes, swirls, tips, ribbons and window cakes"; `wipe()` also clears Pantry items, streaks, bests, the Baker's Notebook and the seen coach/technique flags, and keeps the four settings. The saved-data list also missed the seen hints/technique cards. | low | `lib/screens/privacy_note_screen.dart`, `test/screens/meta_screens_test.dart` | Text now matches `wipe()` and the saved keys; the test checks each item. Still no names, emails, URLs or addresses. |
| Comment said a book has "at most 12 plates" (Grand Bake Show has 14). | low | `lib/screens/order_books_screen.dart` | Comment corrected (the list is not lazy, so behaviour was already right). |
| A haptics comment called a Pantry buy "a purchase". | low | `lib/audio/haptics.dart` | Reworded ("a Pantry buy (earned tips only)") so nothing reads like IAP. |

## Open / needs a decision
None. Both earlier open items were settled on 2026-12-08:

| Issue | Decision and fix | Where |
|---|---|---|
| The Today's Special Order Card kept the date it opened with; left open past midnight, its sketch showed yesterday's cake. | Fixed. The card re-checks the date when the app returns to the front and again on Start Piping, so the sketch, today's best and the run always show the same day. A test moves the clock past midnight and checks the card updates. | `lib/screens/order_card_screen.dart`, `test/screens/flow_hub_test.dart` |
| `sugar3` and `flawless` count campaign and Special cakes only, not Lunch Rush cakes. | Kept the rule (8-second Rush cakes would make the gold Flawless ribbon almost free, and `sugar3` can't happen there). The rule was only in the GDD, so the ribbon text now says it: "...in one order or Special cake". | `lib/data/ribbon_defs.dart`, `docs/GDD.md` |

## Audit checklist
- Build and assets: pass. Every `assets/art/*`, `assets/sfx/*` and font referenced exists and is declared (`test/audio/sfx_assets_test.dart`, contact sheet); Baloo 2 renders on web; dependencies are only `shared_preferences` and `audioplayers`; nothing fetches at runtime; `debugShowCheckedModeBanner: false`.
- Flow: pass. Every GDD §7 screen exists and is reachable; results replace the Piping route; back targets match §7; no generic "Play"/"Settings" (copy-scan test).
- Gameplay: pass. All 46 orders compose and pipe to 3 swirls (engine tests); win/lose fire once (`_ended` guard, phase `done`); Whisk Break freezes the run, Rush clock, Sugar Rush, countdown and audio, clears pads, and only new pointers count after Carry On; app background opens the Whisk Break; coach pauses with live pads; dials per book from `BOOKS`.
- State and saving: pass. Swirls, bests, unlocks, candle streak (incl. clock-moved-back case), Rush milestones paid once, window rules (2+ swirls, replace on more points, cap 30), ribbons, wipe keeps settings (store tests).
- Settings: pass. Sound, Music, Vibration and Calm motion apply at once and persist; system reduce-motion locks Calm motion on.
- Screens and layout: pass (phase 9 overflow tests at 360×640 and 430×932, fresh and rich progress; checked again in the web preview).
- Stability and performance: pass after the `piped` fix. Ticker, animation controllers, page controller and listeners are disposed; animated layers sit in `RepaintBoundary`.
- Docs: plan statuses match reality.

## Verification
- flutter analyze: No issues found
- flutter test: 269 passing (267 before + 1 new in the hunt + 1 for the midnight Special card)
- Manual checks (web release build served locally at 360×640): splash → Shop Front, Order Books (opened at order 1 with "pipe here"), Order Card for order 1 with the Fig. A technique plate and Got it, piping order 1 (first coach step "Hold your left thumb for pink" holds the cake), Whisk Break card (Carry On / Start Over / Back to the Shop). Timing-dependent behaviour was checked with the widget and flow tests, not the throttled browser.
- Needs a real phone: thumb-pad multi-touch feel and latency, audio latency and the pipe-bed loop switching, haptics strength, app background → Whisk Break and resume, music after returning from a run, frame rate on a low-end device, adaptive launcher icon.
