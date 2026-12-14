# Phase 02 — Engine

- **Status:** done. Matches the prototype exactly (no deviation): RNG,
  imul32, all 46 orders, the 2026-12-04 Special, Rush k = 0/10/25, both
  scored plays offline and live. Rounding: `(x*1000).round()/1000`
  (re-exporting the fixtures with Python's half-even `round` gives the
  identical file, so no time lands on a half). Fixtures are embedded in
  `test/engine/fixtures_data.dart` for the Chrome run (checked equal to the
  file on the VM). Shared grading core: `lib/engine/grading.dart`.
  Additions beyond the API block: `rushSeed`, `playRecording`, `historyOf`,
  `PipingRun.events`, `slumpTime`, `sugarRushCarry`. 36 tests. Web: the
  Chrome test runner fails to load any suite here (environment), so the
  RNG/composer/plays fixtures were compiled with dart2js and run in Node:
  1731 checks, 0 failures.
- **Depends on:** 1
- **Can run in parallel with:** 3, 7

## What
The pure-Dart rules in `lib/engine/`, matching `docs/prototype/pipe_sim.py`
exactly, with tests.

## Why now
Every screen that shows or plays a cake needs the composer and the run.

## Scope (build only this)
- Apply the phase-1 API notes marked "to add / to change in phase 2"
  (`seedBump`, `orderSeed`, `rushBaseSeconds = 1.75`, the extra `Rules`
  constants, `PipingRun.decided`, `RunResult.dotBlobs` / `bellSlips`).
- `rng.dart`: `Mulberry32` identical to the prototype. Dart ints are 64-bit
  on Android but JS doubles on the web, so every 32-bit multiply goes
  through `imul32` (16-bit halves, low 32 bits, as the prototype's
  `imul32`), and every add is masked with `& 0xFFFFFFFF`. Must reproduce
  `fixtures.json` `rng` and `imul32`.
- `composer.dart`: `CakeSpec compose(int seed, Dials d)` — same RNG draw
  order as `compose()` in the prototype, incl. bell rests and merging.
  Round each mark's `t0`/`t1` and each bell time when it is added with
  `(x * 1000).round() / 1000`; never round the running `t`. The `joined`
  draw happens only when `joined > 0` and the mark is a non-cream band.
- `orders.dart`: the 46 orders (titles, customers from GDD §4), the 4 books,
  `Dials` interpolation computed exactly as `a + (b - a) * (i / (n - 1))`
  per dial, `swaps` rounded with `.round()` (half away from zero; no value
  lands on .5, so it equals the prototype). Seeds:
  `orderSeed(n) = 1000 + n*7919 + seedBump[n-1]*104729` with the 46-entry
  table (GDD §3); `dailySeed(day) = imul32(y*10000 + m*100 + d, 2654435761)`;
  `cakeForRush(runSeed, k)` seeds `(runSeed*131 + k) & 0xFFFFFFFF`.
  `rushDials(k)`: divide band and gap dials by `sp = min(1.9, 1 + 0.045*k)`,
  then floor `gapMin` at 0.22 and `gapMax` at 0.3.
- `scorer.dart`: `scoreRecording(CakeSpec, List<PipedRun>)` (offline, same
  as prototype `play()` with no carry), `starsFor`, `slumpLimit`.
- `run.dart`: `PipingRun` live state machine (GDD §2.2–2.4): pads →
  frosting with bell swaps; fixed 1/120 s substeps inside each `advance`
  with the pad state set for the frame; grades each mark when the line
  passes `t1 + GRACE` and each gap core at its end, sampling at sample
  midpoints exactly as the prototype; points in the order of GDD §2.3
  (integer form `base * (20 + min(flowBefore, 20)) ~/ 20`, ×2 in Sugar
  Rush, golden bonus +150 inside `base`, Smudge flat −25, total clamped at
  0, then flow and streak); Sugar Rush 6 s of cake time, not counting the
  lead-in for a carried Sugar Rush; slips and slump (ends immediately);
  `decided`; finish at `lastMark.t1 + 0.6`; records piped runs; `result()`;
  carries flow, streak and Sugar Rush left between Lunch Rush cakes.
  Pausing is the caller's job (stop calling `advance`).
- `rush.dart`: `RushSession` (GDD §5.2): clock 30 s, ticks during the
  lead-in, cake, finish, 0.9 s slump animation and 0.8 s hand-off;
  `cakeFinished` is called when the run is `decided` and only while the
  clock is above 0; served adds `1.75 + 9*acc` at once; milestones 5…50
  reached this run; served count; points.
- Tests in `test/engine/`, reading `docs/prototype/fixtures.json`
  (format below): RNG and `imul32`; `seedBump` equals the Dart table;
  composer equals the fixture for **all 46 orders**, the 2026-12-04 Special
  (incl. its seed `2941667092`) and Rush k = 0, 10, 25 (times within 1e-9,
  bells, golden flags, dials within 1e-12); both `plays`: feeding the
  recorded `piped` runs into `scoreRecording` and into a `PipingRun` (pads
  set from the recording at each 1/120 s step) gives exactly the fixture's
  `events` (time within 1e-9, mark index, grade, gain, running total) and
  `result`; every order, 7 sample days and Rush cakes k = 0..60 piped
  perfectly by a test bot give 3 swirls and never slump; slump at the
  limit; Sugar Rush after 8 Neats, 6 s long, 8th Neat not doubled; Rush
  clock: a cake whose last grade comes after the clock hits 0 doesn't
  count.

## Fixture file format (`docs/prototype/fixtures.json`, `"format": 2`)
- `rng`: `{seed: 12345, next: [20 doubles]}` — `Mulberry32(12345).next()`.
- `imul32`: `[[a, b, low32(a*b)], …]`.
- `seedBump`: 46 ints (index 0 = order 1).
- `orders`: `{"1": cake, …, "46": cake}`.
- `daily`: `{"2026-12-04": cake + {ymd: 20261204}}`.
- `rush`: `{"0" | "10" | "25": cake + {runSeed: 777, k}}`.
- `cake` = `{seed, dials: {length, band_min, band_max, gap_min, gap_max,
  dot, cream, golden, joined, swaps, ramp}, marks: [[t0, t1, frosting
  (1 pink, 2 mint, 3 cream), kind ("band" | "dot"), golden (bool)], …],
  bells: [t, …], endTime}`.
- `plays`: `[{order, piped: [[t0, t1, frosting], …] (times are k/120),
  events: [[time, markIndex (-1 = gap), grade ("neat" | "fine" | "blob" |
  "smudge"), gain, totalAfter], …], result: {acc, stars, points, neat,
  fine, blob, smudge, golden_neat, rushes, longest, slump_time}}]`.

## Out of scope
UI, persistence, audio.

## References
- docs/GDD.md §2, §3, §4, §5 · docs/prototype/pipe_sim.py · fixtures.json

## Verify
`flutter test test/engine` all green; `flutter analyze` clean.

## On completion
Set Status to done with notes (and any deviation from the prototype, which
must be fixed in the prototype too); update docs/IMPLEMENTATION_PLAN.md.
