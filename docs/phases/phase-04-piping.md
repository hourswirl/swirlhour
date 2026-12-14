# Phase 04 — Piping screen and Piping Lessons

- **Status:** done (piping screen, run controller, thumb pads in
  `lib/widgets/thumb_pads.dart`, frosting painter, Whisk Break, coach, Lunch
  Rush UI, Piping Lessons; `test/screens/piping_test.dart` green, analyze
  clean)
- **Depends on:** 1, 2, 3
- **Can run in parallel with:** 5, 6

## What
The gameplay screen for all three modes, the shared frosting renderer, and
Piping Lessons (which reuses the thumb pads and the frosting painter).

## Why now
It's the heart of the game; results screens and the window show what it
records.

## Scope (build only this)
- `lib/widgets/frosting_painter.dart`: real implementations of the API fixed
  in phase 1: mark guides (dotted outline + faint pattern), frosting fills
  with patterns (pink stripes, mint dots, cream outlined), piped runs in the
  six tip styles (DESIGN_LANGUAGE "Piping tip styles"), golden cherry,
  bell marker, `CakeSketch` (Order Card strip) and `PipedCake` (cake on a
  stand from a recording, drawn with the record's own tip).
- `lib/screens/piping/thumb_pads.dart`: `ThumbPads` (API in phase-01):
  left/right halves of the bottom 42%, multi-touch, a pointer belongs to the
  pad it went down on until it lifts, pointer cancel = lift, touches above
  the zone ignored, `clear()` drops every held pointer until it lifts.
- `lib/game/run_controller.dart`: owns a `PipingRun` (and `RushSession` in
  Lunch Rush) and a `Ticker`. Each frame: read the pad state once, `dt` =
  frame delta capped at 1/30 s, `advance(dt)` (GDD §2.2). Pause/resume,
  lifecycle pause, Whisk Break clears the pads, coach pauses (clamp `dt` to
  stop at the coach point). Lunch Rush: tick the clock through the
  lead-in, cake, finish, slump animation and hand-off; call
  `cakeFinished` when the run is `decided` and the clock is above 0; end
  the run at 0 or on "Back to the Shop" (GDD §5.2). Saves the result
  through `ProgressStore.record*` (`recordSpecial` with the date the run
  started), then `pushReplacementNamed` to the result route with its args.
- `lib/screens/piping/piping_screen.dart` + parts: cake strip painter with
  the time→height integral (GDD §2.5), piping line, two bags (squeeze, swap
  animation 0.8 s before each bell), thumb pads, HUD (whisk button,
  progress, slump slices `icon_slice_whole` / `icon_slice_crumbled`,
  points), flow counter, Sugar Rush gauge/banner/border, grade pop-ups,
  first-cake coach (GDD §6.5: steps keyed to the first pink mark, the first
  mint mark and the first gap, in time order), Lunch Rush clock + "+N s" +
  served count + last-5 s pulse and tick (calm motion: colour change only),
  slump animation (calm: fade to `slumped_cake.png`), finish delay.
- `whisk_break.dart`: pause overlay (GDD §6.6) incl. leave confirm and the
  3-2-1 (`Sfx.countdownTick`, `Sfx.countdownGo`) / "Ready" resume.
- `lib/screens/piping_lessons_screen.dart` (GDD §6.14): 4 plates, each a
  looping 6 s practice strip using a small `PipingRun` on a fixed mini
  cake, `ThumbPads` and the frosting painter, live grade feedback, plate
  titles and lines from the copy sheet, previous/next arrows.
- Calls `Audio`/`Haptics` APIs (stubs until phase 8) at the right moments.
- Use art from `assets/art/` when present (bags, sponge, turntable,
  icons); draw simple fallbacks if a file is missing.
- Widget tests in `test/screens/piping_test.dart` with calm motion on,
  `Audio.disabled = true`: run starts, pads pipe, pause freezes time and
  clears held pads, a perfect scripted run reaches Order Up!, slump reaches
  Cake Slumped, the order-1 coach pauses at its three points, Piping
  Lessons shows feedback for a scripted press.

## Out of scope
Result screens, hub, other meta screens, final art.

## References
- docs/GDD.md §2, §5.2, §6.5, §6.6, §6.14 · docs/DESIGN_LANGUAGE.md (HUD,
  motion, tips) · docs/phases/phase-01-setup.md (API)

## Verify
`flutter test test/screens/piping_test.dart` green; analyze clean; the web
preview shows a scrolling cake that responds to two mouse/touch pads, and
Piping Lessons responds the same way.

## On completion
Set Status to done with notes; update docs/IMPLEMENTATION_PLAN.md.
