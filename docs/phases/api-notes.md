# Engine and data API notes (from phases 2 and 3)

The exact signatures are in `docs/phases/phase-01-setup.md` ("Public API
(fixed)") and in the code. This file adds what was settled while building
phases 2 and 3, and how screens should call them.

## Engine (`lib/engine/`)

- **Units:** seconds of cake time. 0 is the start of the lead-in.
- **Driving a run each frame:**
  1. Call `run.setPads(left:, right:)`.
  2. Call `final events = run.advance(min(dt, 1/30))`.

  Inside `advance`, time moves in fixed 1/120 s substeps, and leftover time
  carries to the next call.
- **Nothing throws.** `advance` returns `[]` once `run.finished` is true
  (slumped, or time has reached `endTime`).
- **Don't write to `run.time`.**
- **`GradeEvent`:** `points` is the gain from that grade. A Smudge has
  `markIndex == -1`. Use `run.points` for the running total.
- **`run.sugarRush`** is true only while points are being doubled. A Sugar
  Rush carried over waits through the lead-in, and during that wait
  `sugarRushLeft` already shows the time.
- **Getters added to `run`:** `decided`, `slumpTime`, `sugarRushCarry`,
  `events`.
- **`result(abandoned: true)`** returns `RunEnd.abandoned` with 0 swirls.
- **`RunResult`** has `dotBlobs` and `bellSlips` for the Cake Slumped hint.
  A bell slip is a Blob or Smudge within 1.2 s after a bell.
- **Lunch Rush hand-off:**
  1. Each frame, call `run.advance(dt)` and `session.tick(dt)` with the same
     `dt`.
  2. On the frame `run.decided` first turns true, and only if
     `!session.over`, call `session.cakeFinished(run.result())` once. It
     returns the seconds added; show them as "+{s} s".
  3. Keep advancing until `run.finished`. If the cake slumped, tick
     `Rules.slumpAnim` instead. Then tick `Rules.rushHandOff`.
  4. Call `run = session.nextRun(run)`. It carries over flow, streak and
     Sugar Rush.
  5. When `session.over` is true, the run ends immediately.

  The caller sets `runSeed`: the start time in ms masked to 31 bits.
- **Order data:** `orders.dart` has `books`, `orders`, `orderInfo(n)`,
  `bookOf(n)`, `cakeForOrder(n)`, `cakeForDate(d)`, `cakeForRush(seed,k)`,
  `rushSeed`.
- **`Mark` has no `==`.** Compare its fields.

## Data (`lib/data/`)

- **Campaign order:** after every served, refused or slumped run, call
  `store.recordOrder(n, result, now: DateTime.now())`. It returns a
  `ResultReport`; pass that on in `OrderUpArgs` or `SlumpedArgs`.
- **Today's Special:** call `store.recordSpecial(args.day, result)`, where
  `day` comes from `PipeArgs.special(day)`, the date the run started. The
  report has `streak`, `previousStreak` and `firstSpecialToday` (for the
  "+15 tips" line).
- **Lunch Rush:** call `store.recordRush(summary)` once per run, either at
  clock-out or on Back to the Shop. Fill `ClosingArgs` from the report's
  `newBestCakes` and `newBestPoints`.
  - A milestone listed in both `report.milestonesReached` and
    `report.milestones` shows "+N tips". Take N from its `TipLine`.
  - A milestone only in `report.milestonesReached` shows "reached".
- **`ResultReport`** has:
  - `tipsEarned` and `tipLines` (`TipLine(source, count, tips)`, where
    `TipSource` is one of swirls, golden, firstServe, firstSpecialToday,
    rushCakes, milestone);
  - `newBest` (false on an order's first serve), `firstServe`,
    `addedToWindow`, `newRibbons`;
  - `streak`, `previousStreak`, `streakChange`;
  - `milestones`, `milestonesReached`, `newBestCakes`, `newBestPoints`.
- **Shop Front:** call `store.refreshStreak(DateTime.now())` whenever the hub
  shows or the app resumes. Show "Today's best" only when
  `special.day == ymd(today)`.
- **Pantry:** `buy(id)` returns a bool. Ribbons earned by buying don't come
  back in a report; they show up in `unseenRibbons`.
- **Refused attempts aren't saved as order records.** `order(n)` stays null
  until the order is served.
- **Wipe** clears everything except the four settings.
- **Ribbon judge:** `judgeRibbons(RibbonSnapshot, {cake})` in
  `ribbon_judge.dart`. The store already calls it.
- **Campaign index:** `campaign_index.dart` holds a copy of the order titles
  and book ranges; they match `orders.dart`.

## Sound and haptics (stubs until phase 8)

- **Sound:** `Audio.instance.play(Sfx.x)`. The `Sfx` values include
  `countdownTick`, `countdownGo`, `ribbon`, `newBest` and `swirl`.
- Call sound and haptics at the right moments now. Phase 8 makes them real.
