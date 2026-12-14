# Phase 05 — Flow screens

- **Status:** done (Splash, Shop Front, Order Books, Order Card + Fig. A–D plates and Special/Rush variants, Order Up!, Cake Slumped / Order Refused, Closing Time; helpers in lib/screens/flow/ and lib/screens/results/result_parts.dart; tests in test/screens/flow_hub_test.dart and flow_results_test.dart)
- **Depends on:** 1, 2, 3
- **Can run in parallel with:** 4, 6

## What
Splash, Shop Front hub, Order Books, Order Card (incl. technique plates and
the Special / Lunch Rush variants), Order Up!, Cake Slumped / Order Refused,
Closing Time.

## Why now
The navigation spine around the piping screen.

## Scope (build only this)
- `splash_screen.dart` (GDD §6.1, "Fig. 1" caption), `shop_front_screen.dart`
  (§6.2: layered storefront from `shop_facade.png` + awning + sprites, each
  a tappable region with the Semantics label from the copy sheet; window
  shows the 6 newest `PipedCake`s; locks for Special/Rush; door shows
  "All orders served" when `nextOrder == 47`; calls `refreshStreak` and
  redraws whenever the hub comes back into view (route return and app
  resume); "new" ribbon tag; "Piped today" with `icon_check`),
  `order_books_screen.dart` (§6.3), `order_card_screen.dart` (§6.4 + Special
  rules/best/streak + Lunch Rush rules/best), `results/order_up_screen.dart`
  (§6.7), `results/cake_slumped_screen.dart` (§6.8 incl. hint selection from
  `RunResult.smudges`, `dotBlobs`, `bellSlips`),
  `results/closing_time_screen.dart` (§6.9: "Milestones" list, "+N tips"
  for those in `report.milestones`, "reached" for the rest of
  `summary.milestones`).
- Technique plates Fig. A–D as small animated diagrams (CustomPainter).
- Result screens read the args from `routes.dart`, show the recorded cake via
  `PipedCake`, and play swirl/tips/new-best/ribbon moments via `Audio`
  (`Sfx.swirl`, `Sfx.tips`, `Sfx.newBest`, `Sfx.ribbon`).
- Use singular forms at 1 and the contrast rules (no gold or caramel text
  on plates; DESIGN_LANGUAGE).
- Back behaviour per GDD §7.
- Widget tests in `test/screens/flow_test.dart`: hub regions navigate, books
  lock/unlock from store state, Order Card shows technique plate once,
  result screen buttons route correctly, hub door after order 46.

## Out of scope
The piping screen, meta screens, final art (use what's in assets).

## References
- docs/GDD.md §4–§7, §11 · docs/DESIGN_LANGUAGE.md · docs/phases/phase-01-setup.md (API)

## Verify
`flutter test test/screens/flow_test.dart` green; analyze clean.

## On completion
Set Status to done with notes; update docs/IMPLEMENTATION_PLAN.md.
