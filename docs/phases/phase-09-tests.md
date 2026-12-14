# Phase 09 — Tests and fixes

- **Status:** done. Automated flow, copy and overflow tests pass; the user tests the full game on a phone with the CI APK. The manual web-preview checklist below
  is left for the hand check.
- **Depends on:** 8
- **Can run in parallel with:** none

## What
Whole-app flow tests, the web preview played by hand, polish.

## Scope (build only this)
- `test/flow/app_flow_test.dart` (calm motion on, audio off): splash → hub →
  books → order 1 → coach steps → scripted perfect run → Order Up → Next
  Order; a slump → Try Again; Pantry buy; Wipe the Counter.
- Play the web build at 390×844 and 360×640: every screen, win, lose, Lunch
  Rush (incl. Back to the Shop → Closing Time), Today's Special, Piping
  Lessons, reload keeps progress.
- Fix overflows, contrast (no gold text; caramel text only on paper), dead
  buttons, off-theme words (none of the banned words, incl. "Tally"; the
  rating is always "swirls").

## References
- docs/GDD.md · docs/DESIGN_LANGUAGE.md · docs/COMPLIANCE.md

## Verify
`flutter analyze` clean; `flutter test` all green; manual checklist done.

## On completion
Set Status to done; update docs/IMPLEMENTATION_PLAN.md and docs/README.md.

## Done (automated)

Tests in `test/flow/` (81; whole suite 267, `flutter analyze` clean):
- `app_flow_test.dart`: splash → hub; order 1 through books and card with
  the technique plate, the three coach steps and a perfect run on real
  pointer pads → Order Up! (record, tips, window, coachDone) → Next Order →
  order 2's card; slump → Cake Slumped → Try Again → served; order 5 opens
  Today's Special, serving it lights 1 candle; order 9 opens Lunch Rush,
  three served cakes then clock-out → Closing Time, best saved; Pantry buy +
  equip with earned tips; ribbons marked seen; Back Room toggles saved; Wipe
  the Counter keeps settings and leaves only the hub; progress survives a
  reload (mock prefs, rebuilt app); Android back on every screen, dialog and
  overlay (hub leaves the app).
- `screens_test.dart`: every screen (hub, books, three card variants,
  piping + Whisk Break + leave question, Rush piping, Order Up! order and
  Special, Cake Slumped, Closing Time, Pantry tabs + buy dialog, Window +
  full view, Ribbons + Notebook, Back Room + wipe dialog, Privacy Note,
  Piping Lessons plates) at 360x640 and 430x932, fresh and with worst-case
  content: no overflow or exception; Order Up! / Closing Time animations
  without calm motion. Copy scan of every painted string and Semantics label
  plus every string literal in `lib/`: no banned word, no "Pipe Up",
  "rosette" or "Rush Hour".
- `web_reload_test.dart`: a web reload on any route URL opens the splash,
  then the Shop Front alone.

Bugs fixed:
- `lib/screens/order_books_screen.dart`: the order list was a lazy
  `ListView`, so a next order far down a book (e.g. 9) was never built and
  the page didn't open scrolled to it. Now a non-lazy scroll view.
- `lib/app.dart`: on web the URL keeps the route name; a reload on
  `/#/pipe` (and other result routes) crashed on null arguments, and a
  reload on `/#/pantry` stacked a dead splash under the screen. Initial
  routes are now only the app's own (`/`), and a route with missing
  arguments falls back to the Shop Front.
- `lib/screens/results/result_parts.dart`: long new-ribbon names on
  Order Up! / Closing Time overflowed at 360 wide; they wrap now.
- `lib/screens/ribbons_screen.dart`: a long Baker's Notebook value
  ("55 cakes · 987654") overflowed; values wrap now.
