# Swirl Hour — Game Design Document

> A two-thumb cake piping rush. A tall celebration cake scrolls down past
> two piping bags; recreate the customer's sketch in frosting before the
> cake runs out, keep your flow going into a Sugar Rush, and fill your shop
> window with cakes you made yourself.
>
> Platform: Android phones (Flutter), portrait, fully offline. No ads,
> purchases, accounts, network, analytics or permissions.
> **Rules are proven in `docs/prototype/pipe_sim.py`; the Dart engine must
> match it constant-for-constant** (RNG, seeds, composer, scoring, points,
> flow, Sugar Rush, slump, Lunch Rush clock). `docs/prototype/fixtures.json`
> holds reference cakes and scored plays the engine tests compare against.
> `docs/prototype/results.txt` holds the measured difficulty curve.

---

## 1. Concept and loop

You are the new piper at **Sprinkleforge Bakery**. Customers (cheerful
woodland and seaside animals) bring sketch cards for tall celebration
cakes. On the turntable the cake **scrolls down** past a piping line near the
bottom of the screen. Its surface shows the customer's design as **dotted
guide marks** (like the plates in an old cake-decorating manual). Hold your
**left thumb** to pipe **pink**, your **right thumb** to pipe **mint**, **both
thumbs** to pipe **cream**. Lift between marks or you smudge the cake.

Loop: **Shop Front** (hub) → open an **Order Book** → pick an order →
**Order Card** (the sketch, the customer, any new technique) → **pipe the
cake** (14–46 s of rush) → **Order Up!** (cake spins on the stand, piped
swirls for the rating, tips into the jar, the cake goes in the window) →
next order. Or ring the bell for **Lunch Rush**, or pipe **Today's Special**.

Why people come back:
- **Swirls** (0–3 piped swirls rate every cake) and a best score per order.
- **Sugar Rush**: eight Neat marks in a row sets off six seconds of double
  points with golden sprinkles. Chasing it is the moment-to-moment thrill.
- **Lunch Rush**: an endless clock race; each served cake buys time and the
  cakes speed up. A personal best and milestones to chase.
- **Today's Special**: one new cake every day, the same for everyone with
  that date, with a **candle streak** for consecutive days.
- **The Window**: campaign and Today's Special cakes served with 2+ swirls
  are saved *exactly as you piped them* and displayed in your shop window.
- **The Pantry**: spend earned tips on piping tips, cake stands, sprinkle
  bursts and shop awnings that change how your cakes and shop look.
- **Ribbons**: 24 local achievements, plus the **Baker's Notebook** (stats).

Session length: one order 14–46 s; a sitting 3–10 minutes.

## 2. How it plays

### 2.1 The cake and the line

- Time is the engine's unit. A cake is a list of **marks** (segments)
  `(t0, t1, frosting, kind, golden)` in seconds after the run starts, plus a
  list of **bell** times (bag swaps).
- Frostings: `pink` (1), `mint` (2), `cream` (3 = both thumbs).
- Kinds: `band` (hold through it) and `dot` (a 0.16 s dollop: a quick tap).
- `golden`: a band with a **golden cherry** on it. Piping it Neat earns
  bonus points and tips.
- Before the first mark there is **1.6 s** of plain cake (`LEAD_IN`).
- The **piping line** sits at 72% of the screen height. The cake surface
  above the line shows what is coming; the area below it shows what you
  piped.

### 2.2 Input and time

- The bottom **42%** of the screen is two thumb pads: the left half is the
  **left bag**, the right half the **right bag**. Multi-touch: each pad is
  down while at least one pointer that went down on it is still down. A
  pointer belongs to the pad it went down on until it lifts, even if it
  slides across.
- A pointer cancel event counts as a lift. Touches that go down above the
  pad zone are ignored by the pads.
- The frosting piped at any moment:
  - both pads down → `cream`;
  - only the left pad → the left bag's colour (`pink` at the start);
  - only the right pad → the right bag's colour (`mint` at the start);
  - none → nothing.
- **Bag swap bells** (Order Book 4, Today's Special): at each bell time the
  bags trade places, so the left bag pipes mint and the right pink, until
  the next bell. The bags arc past each other for 0.6 s and land exactly
  on the bell, the instant the colours swap, so the bag under each thumb
  always matches what it pipes (calm motion: they jump at the bell); a bell
  icon rides on the cake at the bell time, and the bell sound plays when the
  line reaches it. Cream is both thumbs no matter what.
- **Time**: the piping screen runs on one `Ticker`. Each frame, the pad
  state is read once and the engine advances by the frame's `dt`, capped at
  1/30 s. Inside a frame the engine steps in fixed 1/120 s substeps with
  that pad state. So on a lag spike the cake slows down for that frame; it
  never skips marks. The piped history is stored at 120 Hz (see 2.4).
- **Pause and pads**: when the Whisk Break opens (or a coach step pauses,
  see 6.5), time stops. On a Whisk Break all pads are cleared (treated as
  lifted). After Carry On, only pointers that go down after the resume
  count; a finger held through the pause does nothing until it lifts and
  presses again.

### 2.3 Scoring (as `play()` in the prototype)

Constants: `GRACE = 0.09 s`, `DOT_CORE = 0.06 s`, `PERFECT_COV = 0.90`,
`GOOD_COV = 0.60`, `SMEAR_OK = 0.06 s`.

- **Core window** of a mark: for a dot, or any mark shorter than
  `2*GRACE + 0.05`, the core is the midpoint ± 0.03 s; otherwise
  `[t0 + GRACE, t1 - GRACE]`.
- **Sampling**: grades read the 120 Hz piped history. A window `[a, b)` has
  `n = int((b - a) * 120)` samples (at least 1 for a mark); sample `k` is
  the frosting piped at `a + (k + 0.5)/120`, looked up as history index
  `int(t * 120)`.
- **Coverage** = the share of a mark's core samples whose frosting equals
  the mark's frosting.
- **Grade**, decided when the line passes `t1 + GRACE`:
  `Neat!` (coverage ≥ 0.90), `Fine` (≥ 0.60), `Blob` (below).
- **Gaps**: the stretch before the first mark (from 0 to `LEAD_IN`) and every
  space between marks, shrunk by `GRACE` at both ends (ignore gaps whose core
  is ≤ 0.02 s). Piping for more than `SMEAR_OK` seconds inside a gap core
  (8 or more samples) is a **Smudge**, decided when the line passes the gap
  core's end. Grades therefore arrive in time order: lead-in gap, mark 1,
  gap, mark 2, …
- **Slips** = Blobs + Smudges. **Slump limit** =
  `max(4, ceil(0.22 * markCount))`. When slips reach the limit, the cake
  **slumps**: the run ends at once (lose). Accuracy then counts only the
  grades made before the slump.
- **Accuracy** = `max(0, (neat + 0.5*fine - 0.5*smudges) / markCount)`.
- **Swirls** (the rating): 3 if accuracy ≥ 0.94, 2 if ≥ 0.80, 1 if ≥ 0.62,
  else 0. 0 swirls = **Order Refused** (lose) even without a slump.
- **Points** (display score, best per order), worked out for each grade in
  this order:
  1. `base` = Neat 100, Fine 50, Blob 0. A golden cherry mark graded Neat
     adds the **golden bonus**: `base += 150`.
  2. `points = base × (1 + 0.05 × min(flowBefore, 20))`, rounded down to a
     whole number (integer form: `base * (20 + min(flowBefore, 20)) ~/ 20`).
     `flowBefore` is the flow before this grade.
  3. `× 2` if a Sugar Rush is active at the grade's time.
  4. A **Smudge** is a flat **−25** (never multiplied).
  5. The running total never goes below 0 (clamped after each grade).
  6. Then update flow and streak (below). So the 8th Neat that starts a
     Sugar Rush is **not** doubled.
- **Flow**: +1 on each Neat; a Fine keeps it; a Blob or Smudge resets it
  to 0.
- **Sugar Rush**: a streak counter (separate from flow) counts Neats while
  no Sugar Rush is active; a Fine, Blob or Smudge resets it to 0. When it
  reaches 8, a Sugar Rush starts at that grade's time, the streak resets to
  0 and the Sugar Rush lasts **6.0 s** of cake time. While it runs, the
  streak stays at 0. It can trigger again after it ends. It ends early if
  the cake ends.

### 2.4 What is recorded

The run stores the piped frosting as a run-length list
`[(t0, t1, frosting)]` with times rounded to 1/120 s, for the Window and the
Order Up reveal. A typical cake is under 120 runs.

### 2.5 Visual speed

The cake scrolls at `200 dp/s × speedMul(t)` where
`speedMul(t) = 1 + ramp * clamp((t - LEAD_IN)/length, 0, 1)` (the same
`ramp` dial the composer used, so "rush orders" visibly speed up). The
renderer converts time to height with the integral
`y(t) = 200 * (t + ramp * (t - LEAD_IN)^2 / (2*length))` for `t > LEAD_IN`
(and `200*t` before). A mark's on-cake height is `y(t1) - y(t0)`.

## 3. The composer (levels are composed answer-first)

All 46 orders, Today's Special and Lunch Rush cakes come from one composer
with a seeded RNG (`mulberry32`, exactly as the prototype; never Dart's
`Random`). Every 32-bit multiply uses `imul32` (16-bit halves, low 32 bits)
so web and Android builds get the same bits. The target pattern *is* the
answer, built inside human timing limits, so every cake is winnable; a test
pipes every order perfectly and checks 3 swirls.

Composer (see `compose()` in the prototype for the exact order of RNG
draws, which the Dart port must keep):
1. `t = LEAD_IN`; plan bells at `LEAD_IN + length*(i+1)/(swaps+1)`.
2. Loop: if a planned bell is due (`t ≥ plan`), record a bell at
   `t + 0.5` (rounded like step 9), add a 1.0 s rest, continue.
3. `speedMul = 1 + ramp*(t - LEAD_IN)/length`.
4. With chance `dot`: a dot of 0.16 s, pink or mint 50/50. Otherwise a
   band of `range(band_min, band_max)/speedMul`, frosting cream with chance
   `cream`, else pink/mint evenly (one `next()` draw).
5. If it would pass `LEAD_IN + length`, stop.
6. Golden with chance `golden` (bands only; the RNG draw happens for dots
   too).
7. Append the mark; `t += dur`. Only when `joined > 0` **and** the mark is
   a non-cream band is the `joined` chance drawn; if it hits, the next mark
   follows with no gap. Otherwise draw a gap of
   `range(gap_min, gap_max)/speedMul`.
8. Finally merge any two touching marks (end = start within 1e-6) of the
   same frosting into one band (golden if either was).
9. Rounding: each mark's `t0` and `t1` (and each bell time) are rounded to
   3 decimals **when the mark is added**, as `(x * 1000).round() / 1000`
   (halves away from zero). The running `t` itself is never rounded.

**Dials** for book order index `i` (0-based) of a book with `n` orders are
exactly `a + (b - a) * (i / (n - 1))` for every dial, computed in that
order. `swaps` is then rounded half away from zero (Dart `.round()`). No
interpolated `swaps` value lands on .5, so this equals Python's `round` on
every real value; the prototype asserts it.

**Seeds**:
- Order `n` (1–46): `orderSeed(n) = 1000 + n*7919 + SEED_BUMP[n]*104729`,
  where `SEED_BUMP` is the table below (found by the prototype's
  `--search`, so each bot's measured win and 3-swirl rates fall steadily
  within each book).
- Today's Special: `imul32(y*10000 + m*100 + d, 2654435761)` (low 32 bits),
  with the local date the run started. 2026-12-04 → `2941667092`.
- Lunch Rush cake `k` of a run: `(runSeed*131 + k) & 0xFFFFFFFF`, where
  `runSeed` is the start time in ms masked to 31 bits.

`SEED_BUMP` (order: bump):
- Book 1: 1:22, 2:27, 3:1, 4:54, 5:6, 6:56, 7:1, 8:2, 9:32
- Book 2: 10:53, 11:52, 12:36, 13:10, 14:49, 15:42, 16:3, 17:52, 18:51,
  19:57, 20:8
- Book 3: 21:45, 22:41, 23:23, 24:1, 25:28, 26:17, 27:46, 28:44, 29:5,
  30:43, 31:26, 32:52
- Book 4: 33:40, 34:41, 35:58, 36:38, 37:33, 38:6, 39:0, 40:15, 41:8,
  42:41, 43:52, 44:7, 45:1, 46:25

## 4. Order Books (content: 46 orders in 4 books + 2 modes)

Why 46 in 4 uneven books: each book teaches exactly one new technique and
needs room to ramp it; 9 short birthday cakes teach the thumbs, the 14-order
Grand Bake Show is the long climax. The other games in this folder use
40–75 levels in 4–6 chapters; this shape (46; 9/11/12/14) is new.

Dials interpolate linearly from each book's first (`a`) to last (`b`) order
(§3). The seed table keeps the measured difficulty falling steadily within
each book. The full dial tables are `BOOKS` in the prototype and must be
copied exactly.

| Book | Orders | New technique | Finale |
|---|---|---|---|
| 1 **Birthday Counter** | 1–9 | Pink (left) and mint (right) bands, lifting between marks. Golden cherries appear late in the book. | **The Big Burrow Bash** (24 s) |
| 2 **Wedding Tiers** | 10–20 | **Cream** (both thumbs). Rush orders speed up as they rise (ramp). Joined marks (switch colours with no gap). | **The Grand Tiered Gala** (32 s) |
| 3 **Carnival Stall** | 21–32 | **Dots**: quick dollops; holding too long smudges. More golden cherries. | **The Midway Marvel** (36 s) |
| 4 **Grand Bake Show** | 33–46 | **Bag-swap bells**: the bags trade sides mid-cake (1 → 3 bells). | **Grand Finale Showpiece** (46 s) |

Order titles, with the customer in brackets exactly as the Order Card's
"for {customer}" line shows it (`lib/engine/orders.dart`):

1. Pip's 7th Birthday (Pip the Wren) · 2. Grandpa Badger's 80th (Grandpa
Badger) · 3. The Otter Twins Turn 5 (the Otter Twins) · 4. Hazel's
Half-Birthday (Hazel Hare) · 5. Moss's Surprise Party (Moss the Mole) ·
6. Little Fennec's First (Little Fennec) · 7. Captain Puffin's 60th
(Captain Puffin) · 8. Juniper's Sweet Sixteen (Juniper Fox) · 9. The Big
Burrow Bash (the whole warren)
10. Daisy & Dorian (Daisy & Dorian) · 11. The Heron Vows (the Herons) ·
12. The Badgers' Big Day (the Badgers) · 13. Clover & Quill (Clover &
Quill) · 14. The Lakeside Swans (the Lakeside Swans) · 15. Bramble & Bea
(Bramble & Bea) · 16. The Moonlit Moths (the Moonlit Moths) · 17. Pebble &
Pike (Pebble & Pike) · 18. The Orchard Owls (the Orchard Owls) · 19. Sorrel
& Saffron (Sorrel & Saffron) · 20. The Grand Tiered Gala (the whole wedding
party)
21. Ferris Wheel Fairy Cake · 22. Hook-a-Duck Sponge · 23. Juggler's
Jumble · 24. Candy Stripe Stack · 25. Tightrope Torte · 26. Carousel Crown ·
27. Big Top Bundt · 28. Strongbear's Slab · 29. Acrobat's Angel Cake ·
30. Lantern Parade Loaf · 31. Helter-Skelter Spiral · 32. The Midway Marvel
(customers rotate Coco the Parrot, Barnaby Bear, the Stilt Storks: 21, 24,
27, 30 Coco; 22, 25, 28, 31 Barnaby; 23, 26, 29, 32 the Storks)
33. Heat One: Sugar Rush Sponge · 34. Heat Two: Lemon Lattice · 35. The
Judges' Teatime · 36. Ribbon Roll Round · 37. Quarter-Final Gâteau · 38. The
Swap Shuffle · 39. Bell-Ringer's Battenberg · 40. Semi-Final Spire · 41. The
Crowd Pleaser · 42. Golden Whisk Sponge · 43. The Final Proof · 44. Gilded
Gâteau · 45. The Tallest Tier · 46. Grand Finale Showpiece
(judges: Madame Mouflon on 33, 35, 37, 39, 41, 43, 45, 46; Mister Maple
Tortoise on 34, 36, 38, 40, 42, 44)

**Portraits are per book**, not per customer: every Order Card in a book
shows that book's portrait (`customer_book1..4.png`: Pip the Wren, two
swans, Coco the Parrot, Mister Maple Tortoise), whoever the "for" line
names.

Unlocking: order 1 is open; serving an order (≥ 1 swirl) opens the next.
Book N+1 opens when its first order opens. Replays are free and always
allowed.

**New-technique card**: when the player opens order 1, 10, 21 or 33 and
has not yet tapped its "Got it", the Order Card shows a technique plate
first (an animated diagram, "Fig. A–D") with one line of instruction
(flag `techSeen`, set by "Got it"); order 1 also runs the guided **first
cake coach** (§6.5).

### 4.1 Measured difficulty (prototype, 40 runs per order per bot)

Bots press and release with Gaussian timing error σ (35 / 60 / 95 ms). A
cream chord is pressed one thumb first and released one thumb first (a
lag on both ends). See `results.txt`. Within every book, each bot's win
and 3-swirl rates fall steadily (rises of at most 3 points between
neighbouring orders, which is noise).

| Book | Steady (35 ms) | Average (60 ms) | Shaky (95 ms) |
|---|---|---|---|
| 1 | win 100%, 3 swirls 100% | win 100%, 3 swirls 95→92% | win 100→95%, 3 swirls 35→12% |
| 2 | win 100%, 3 swirls 100% | win 100%, 3 swirls 98→80% | win 88→82%, 3 swirls 22→0% |
| 3 | win 100%, 3 swirls 100→60% | win 100%, 3 swirls 90→8% | win 98→20%, 3 swirls ~0% |
| 4 | win 100%, 3 swirls 100→55% | win 100%, 3 swirls 50→0% | win 80→10%, 3 swirls 0% |

Run lengths are 13.8–45.6 s. **Sugar Rush** (mean per cake / share of
cakes with at least one): steady 0.8/78% (book 1) rising to 2.55/100%
(book 4); average 0.7/72% → 1.8/97%; shaky about 0.4/35–45% in every
book. This is the intended curve: everyone serves books 1–2, shaky
players start to fail in book 3, and 3 swirls in book 4 is for steady
hands.

## 5. Modes

### 5.1 Today's Special
- One cake per local date: dials of book 4 order index 4 (0-based within
  the book) with `length = 30` (2 bells). About 32 s, about 34 marks.
- Measured over 30 dates: steady win 100% / 3 swirls 76%; average 98% /
  14%; shaky 39% / 0%.
- Unlimited attempts; the day's best score and swirls are kept.
- **The date**: a run belongs to the local date on which it **started**,
  even if midnight passes during it (`PipeArgs.special(day)` carries it).
- **Candle streak**: serving (≥1 swirl) on date D:
  - if `lastServed` is D: no change;
  - if `lastServed` is the day before D: `streak + 1`;
  - otherwise: `streak = 1`.
  Then `lastServed = D`. The first serve each date pays **+15 tips**.
- **Broken streak**: `refreshStreak(today)` sets the streak to 0 when
  `lastServed` is more than one day before today. If today is *earlier*
  than `lastServed` (the phone's clock moved back), the streak is never
  reset, and a serve on that earlier date updates that day's best only
  (not the streak or `lastServed`).
- The hub chalkboard calls `refreshStreak` and redraws whenever the Shop
  Front comes back into view (route return and app resume).
- Unlocks after order 5 is served (the chalkboard shows a padlock and
  "Opens after / order 5" on two lines until then).

### 5.2 Lunch Rush
- Unlocks after order 9 is served.
- A run of short cakes (`length = 8`) with dials `RUSH_BASE` (prototype)
  compressed by `sp = min(1.9, 1 + 0.045*k)` for cake `k` (0-based):
  `band_min` and `band_max` are divided by `sp`; `gap_min` and `gap_max`
  are divided by `sp` and then floored at **0.22 s** and **0.3 s**.
- **The clock** starts at **30.0 s**. It runs during the lead-in, the
  cake, the 0.6 s finish, the 0.9 s slump animation and the 0.8 s hand-off
  between cakes. Only the Whisk Break stops it.
- **When a cake counts**: a cake is decided when its last mark is graded
  (`last t1 + GRACE`). If the clock is still above 0 at that moment, the
  cake counts. A served cake (≥1 swirl, no slump) then adds
  `1.75 + 9 × accuracy` seconds at once. A refused cake adds nothing; the
  next cake follows anyway.
- **Slump**: in Lunch Rush a slump ends only that cake, at once. It adds
  nothing; the clock runs on through the slump animation and the hand-off.
- **Clock out**: the clock reaching 0 ends the run immediately, even
  mid-cake (a cake not yet decided doesn't count): **Closing Time**.
- **Back to the Shop** from the Whisk Break also ends the run as Closing
  Time. The cake in progress doesn't count; bests, milestones, tips and
  Notebook stats are saved exactly like a normal end.
- Flow, the Sugar Rush streak and any Sugar Rush time left carry over
  between cakes. Sugar Rush time only runs during cake time from the end
  of the lead-in to the cake's end; it waits during the slump animation,
  the hand-off and the next cake's lead-in.
- Measured (prototype, 60 runs): cakes served median **51** steady
  (p10 39, p90 64), **18** average (10–24), **4** shaky (1–8).
- Score shown: cakes served (primary) and points (secondary). Best of each
  saved. Tips: 2 per served cake + golden as §8.
- Notebook counts (`RushSummary`): Neat marks (`neat`), golden cherries,
  Sugar Rushes and longest flow are summed over every cake decided before
  the clock ran out (served, refused or slumped); cakes served and the
  run's seconds are added too.
- **Milestones** (tips, paid once ever): 5, 10, 15, 20, 30, 40, 50 cakes in
  one run: +10, +15, +20, +25, +35, +45, +60 tips. Closing Time lists every
  milestone reached this run: a first-time one shows its tips, a repeat
  shows "reached" with no tip line. Separately, three ribbons (§9) are
  earned at 10, 25 and 40 cakes in one run.

## 6. Screens

All screens are portrait, designed for 360×640 to 430×932 dp, with safe
areas respected. Every screen title and button uses the copy sheet (§11).

### 6.1 Splash (1.6 s)
Buttercream paper (`paper_bg.png`). A round nozzle (`nozzle_round.png`)
pipes along a looping cursive path over a dotted guide of the logo's
outline box, revealing the "Swirl Hour" logo art (`logo.png`: pink piped
lettering with cream fill) behind it, then lifts away; a small "Fig. 1"
caption fades in, then the Shop Front replaces it with the normal screen
transition. Tapping skips (Semantics: "Swirl Hour. Tap to skip"). Calm
motion: the logo simply fades in.

### 6.2 Shop Front (hub)
A full-bleed **illustrated storefront**, drawn like a manual plate, that *is*
the menu. From top to bottom:
The scene is `shop_facade.png` scaled to cover the screen above the
counter strip, anchored to the bottom (short screens crop the plain wall
at the top).
- **Awning** (`awning_<pattern>.png` = equipped awning) above the window.
  The shop sign "Sprinkleforge Bakery" (a small paper board) hangs on the
  wall above the awning when there is room, otherwise it sits on the
  awning itself.
- **The Window** (the facade's window opening): the six most recent window
  cakes on two shelves of three, rendered from their piping records with
  their own tip and stand. Empty: "Serve a cake with two swirls to fill the
  window." above an empty shelf. Tap → The Window.
- Left of the door, **the chalkboard**: "Today's Special" (two lines), the
  candle streak (candle icon + "1 candle" / "{n} candles"), and "Piped
  today" with a check icon if served today. Locked until order 5: a padlock
  and "Opens after / order 5" on two lines. Tap → the Today's Special card.
- **The door** (centre): a framed "Order Books" plate hung over the door
  (tilted −0.8°) with the next order's number and title ("Next: 14 · The
  Lakeside Swans", or "All orders served" once all 46 are served) and total
  swirls "87 / 138". This is the primary action (largest target). Tap →
  Order Books opened at the next order's book.
- Right of the door, **the service bell** (`service_bell.png`) over a paper
  tag: "Lunch Rush", plus "Best: 23 cakes" once a run has served a cake.
  Locked until order 9: the bell is dimmed and the tag shows a padlock and
  "Opens after / order 9" on two lines.
- **Counter strip** along the bottom (paperDeep, wood top edge), four
  items with a label under each: the **tip jar** ("{n} tips"; tap → the
  Pantry), the **teapot** with steam (decoration only), the **ribbon
  board** ("11/24"; tap → Ribbons, marks ribbons seen), and the **apron
  hook** ("The Back Room"; tap → the Back Room).
- Every region is one tappable target with a Semantics label (§11).
- Ambient motion (one 12 s loop): the awning sways ±1.5° every 3 s, two
  steam curls rise from the teapot every 3 s, the newest window cake turns
  once every 6 s; each region squashes on press. Off with calm motion.
- The shop music loop starts whenever the Shop Front shows.
- A new ribbon since the last visit shows a small piped "new" tag on the
  ribbon board.
- When the Shop Front comes back into view it refreshes the streak and the
  chalkboard (§5.1).
- System back on the Shop Front: leaves the app (Android default).

### 6.3 Order Books
A manual's index page titled "Order Books". A **side rail** of four book
tabs on the left (cloth-tab look, book number and name, a swirl total like
"21/27"); locked books are greyed with a padlock and "Opens after order N"
and can't be tapped. The page shows the book's name, then its orders as
**numbered plates** in a single column (not a grid): "Fig. 14 · The
Lakeside Swans", three swirl slots (piped when earned, dotted outlines
when not) and "Best: N" small once served. The next unserved order's plate
is on paper (not paperDeep) under a dotted pink "pipe here" arrow; locked
orders are a dotted outline with "Fig. N" and a padlock. Opens on the book
asked for (the hub asks for the next order's book) and, the first time,
scrolled to the next order. Tap an open plate → Order Card. Back → Shop
Front.

### 6.4 Order Card
A sketch card on the counter:
- Title line "Fig. 7 · Captain Puffin's 60th", customer line ("for Captain
  Puffin", pinkDeep).
- **The sketch** (left, 60 dp wide, the card's full height, in a dotted
  frame): the whole cake's mark pattern drawn as a tall thin strip, start
  at the bottom (dotted marks, frosting patterns, golden cherries, bells),
  so the player can preview the cake.
- Facts (right): the book's customer portrait (§4), swatches/icons for
  what this cake uses (pink, mint, cream, dots, bells, golden cherries),
  the length "~23 s" with a clock icon, best swirls and "Best: N" once
  served.
- Orders 1/10/21/33 until "Got it" is tapped: the technique plate (Fig.
  A–D, animated diagram + one line, see copy sheet) appears above the
  sketch with a "Got it" button; until then "Start Piping" is disabled.
- **Today's Special** variant: title "Today's Special", the rules line, the
  candle streak, the cake's swatches and length, and today's swirls and
  "Today's best: N" once piped today; the sketch is today's cake.
- **Lunch Rush** variant: title "Lunch Rush", the service bell art, the
  rules line, the starting clock "0:30", and "Best: N cakes" with "Points
  N" once a run is recorded; no sketch.
- Buttons: **Start Piping** (primary), back arrow → where it came from
  (Order Books, or the Shop Front for the Special and Lunch Rush).

### 6.5 Piping (gameplay)
Layout, top to bottom:
- **HUD bar** (top safe area, 56 dp): left: the **Whisk Break** button
  (whisk icon, 48 dp); centre: order progress as a thin bag-shaped bar that
  empties as the cake passes; right: **slump meter**: `limit` small cake
  slice icons, one crumbles per slip (whole → crumbled, shape + count, not
  just colour); below it the points.
- **Flow counter** "Flow ×12" under the HUD on the left; the **Sugar Rush
  gauge** (8 piped beads filling) on the right. During Sugar Rush the
  gauge becomes a 6 s countdown ring and the frame gets a golden sprinkle
  border.
- **The cake** (centre, full width minus 24 dp margins, ~60% height): a tall
  sponge on a turntable shown side-on, scrolling down. Upcoming marks are
  dotted outlines filled with a faint frosting pattern
  (pink = diagonal stripes, mint = dots, cream = plain with a chocolate
  outline). Dots are drawn as small dotted circles. Golden cherries sit on
  their band. Bells are drawn as a small bell with a dashed line across the
  cake.
- **The piping line** at 72% height: a dotted chocolate rule with two
  **piping bags** whose tips touch it, the left bag on the left third, the
  right on the right third; each bag shows its current colour + pattern. A
  held bag squeezes (scaleY 0.92) and frosting flows from its tip to the
  line; cream shows both bags squeezing into one swirl in the middle.
- Below the line: what you piped, drawn with the equipped **piping tip**
  style.
- **Grade pop-ups** near the line: "Neat!", "Fine", "Blob", "Smudge", 0.6 s,
  rising 24 dp. Neat also bursts a few equipped sprinkles.
- **Thumb pads**: the bottom 42% (overlapping the lower cake area); subtle
  left/right pad hints (a dotted thumb icon over each pad in the colour it
  pipes) for the first 3 s of each cake and whenever the player hasn't
  touched for 4 s; the coach highlights the pad it waits for.
- **Lunch Rush additions**: the HUD bar's centre shows a big clock ("0:23")
  instead of the progress bar, with the cakes served count ("1 cake" /
  "{n} cakes") beside it; in the last 5 s the digits turn caramel and pulse
  with a tick each second (calm motion: colour only, the tick still plays);
  "+7.4 s" floats up under the clock when time is added. The Lunch Rush
  music loop plays; campaign and Today's Special runs have no music, only
  the pipe beds and effects.

**First cake coach (order 1, first time only)**: three steps, each keyed to
a point on the cake, shown in the order the line reaches them:
- the first **pink** mark: pause when the line reaches its `t0`; line "Hold
  your left thumb for pink"; resume when exactly the pad that pipes pink is
  down;
- the first **mint** mark: pause at its `t0`; "Right thumb for mint";
  resume when exactly the pad that pipes mint is down;
- the first **gap between two marks**: pause when the line reaches the gap
  start (the earlier mark's `t1`); "Lift between marks"; resume when no
  pad is down.

(Order 1 today: pink at 1.6 s, the gap at 2.572 s, mint at 5.545 s.) While
a coach step pauses, the cake and every timer stop but the pads stay live.
The Whisk Break still works during a coach pause (and clears the pads as
usual). Grading is unchanged by the coach. After order 1 the coach never
shows again (flag `coachDone`, set when order 1's run ends for any reason).

**Ending**: when the line passes the last mark plus 0.6 s, the run finishes
→ Order Up! (or Cake Slumped / Order Refused). On a slump the cake wobbles
and sinks softly (0.9 s, no splatter; calm motion: a fade to
`slumped_cake.png`), then → Cake Slumped.

### 6.6 Whisk Break (pause overlay)
Triggered by the whisk button, Android back during a run, or the app going
to the background. Freezes the cake, every timer, the Sugar Rush time, the
Lunch Rush clock and the audio, and clears the pads (§2.2). A card over a
dimmed cake: "Whisk Break" with **Carry On**, **Start Over** (not in Lunch
Rush), **Back to the Shop** (asks "Leave this cake? It won't count." in
campaign/daily; in Lunch Rush it ends the run as Closing Time, §5.2). Carry
On resumes after a 3-2-1 countdown piped in frosting with a tick per digit
and a "go" sound (calm motion: 1 s "Ready").

### 6.7 Order Up! (win result)
"Order Up!" over the order title. The cake, exactly as piped, slides in
from the right onto its stand (equipped tip and stand), settles and turns
once. Then three swirls are piped one by one (earned ones in pink with a
pop and `swirl.wav`, missing ones as dotted outlines), then a results
plate: "New best!" (a replay that beat the saved best; never on a first
serve) and "Off to the window!" tags when they apply, then Accuracy %,
Points, Longest flow ×n, Neat marks, Golden cherries, and Tips +N with its
breakdown lines ("{n} swirls", "{n} golden cherries", "First serve" /
"First serve today", each "+N tips"), then any new ribbons (ribbon art +
name). Sounds as the plate lands: tips, new best, ribbon, and unlock when
the serve opens something (order 5, or a book's last order). Buttons:
**Next Order** (primary; for order 46: **Back to the Books**), **Pipe
Again**, **Shop Front**.
Today's Special win: buttons **Pipe Again** (primary), **Shop Front**, plus
the candle streak line ("Streak: 4 candles!") and a "First serve today
+15 tips" tip line on the first serve of the date.

### 6.8 Cake Slumped / Order Refused (lose)
Title "Cake Slumped" (slump) or "Order Refused" (0 swirls) over the order
title. The cake as piped sits on its stand (sunk and widened after a
slump) with a small flag (`slump_flag.png`), then the swirl row, one hint
line in caramel and "Accuracy N%". The hint comes from the main cause, a
cause that makes up more than half of all slips (Blobs + Smudges), checked
in this order: bell slips (a Blob on a mark starting, or a Smudge ending,
0–1.2 s after a bell) → "Watch the bell: the bags swap sides"; Blobs on
dots → "Dots are quick taps"; Smudges → "Lift your thumb in the gaps";
otherwise "Follow the dotted marks from edge to edge". Buttons: **Try
Again** (primary; for the Special it pipes today's cake), **Order Card**,
**Shop Front**. No tips.

### 6.9 Closing Time (Lunch Rush result)
The music stops and `closing.wav` plays. A sign reading OPEN (drawn in
code) turns over to `closed_sign.png` and swings to rest (1.3 s; calm
motion: already CLOSED). "Closing Time", cakes served (big) over "Cakes
served", "New best!" if the cakes or the points beat the best, then a
plate: Points, Longest flow ×n, Sugar Rushes, a "Milestones" list (§5.2:
"10 cakes · +15 tips" for a first-time milestone, "10 cakes · reached" for
a repeat), Tips +N with its other lines ("{n} cakes", "{n} golden
cherries"), and any new ribbons. Buttons: **Rush Again** (primary),
**Shop Front**.

### 6.10 The Window
"The Window" with the count ("{n} cakes") beside the title. Shelves of
three saved cakes (newest first, up to 30; the oldest drops off), each a
small render of the piping record on its stand with its saved tip style.
Tap → a full view ("{i} / {n}" beside the title): the cake large on its
stand over a plate "Fig. i · {title}" with the date ("4 Dec 2026"),
swirls and "Points N"; swipe left/right between cakes (edge arrows too;
on opening, the page nudges once toward the next cake, not with calm
motion); back closes. Empty state: an empty shelf with three dotted stand
outlines and "Serve a cake with two swirls to fill the window."

What is saved:
- Campaign orders and Today's Special cakes served with **2+ swirls**.
  Lunch Rush cakes are never saved.
- One entry per campaign order (id `order-<n>`) and one per Special date
  (id `special-<yyyy-mm-dd>`). A replay replaces that entry only if it
  scored more points; the replacement moves to the front (newest).
- Each record keeps the piped runs, `endTime`, the stand **and the piping
  tip** equipped when it was piped, so old cakes keep their look.

### 6.11 The Pantry (cosmetic shop)
"The Pantry" with the tips count (gold tip jar icon, "{n} tips") beside
the title. Cloth category tabs along the top: **Piping Tips**, **Cake
Stands**, **Sprinkles**, **Awnings**. Items stand two to a shelf plank on
the paper background, each with a preview (nozzle + piped sample, stand
art, a sprinkle scatter, or awning art), name, price in tips and its
state: **Buy** (cherry button), **Equip** (secondary button) or
**Equipped** (check icon, mintDeep text). Buying asks "Buy <item> for N
tips?" (Not yet / Yes) and plays `buy.wav`. Cannot afford: Buy is
disabled, and the price and "Need N more tips" are caramel (on paper only;
never caramel text on a plate). Items and prices in §8.

### 6.12 Ribbons
Title "Ribbons" with "{n}/24" and a ribbon icon beside it. Two tabs:
**Ribbons** (the 24 ribbons in two columns on the paper: earned = the
ribbon art in its colour, name and one-line description, with a pink
"new" after the name for ribbons earned since the last visit; unearned =
a dotted outline with the description only) and **Baker's Notebook** (one
plate "Fig. 1 · Baker's Notebook" with the stats rows, §9). Opening the
screen marks every ribbon seen (clears the hub's "new" tag).

### 6.13 The Back Room (settings)
A pegboard: **Sound** toggle, **Music** toggle, **Vibration** toggle, **Calm
motion** toggle (reduce motion; also forced on when
`MediaQuery.disableAnimations` is true), **Piping Lessons** (how-to),
**Privacy Note** (privacy screen), **Wipe the Counter** (reset). Each toggle
tag reads "ON" or "OFF" and applies at once. When the system flag forces
Calm motion on, its tag can't be changed and the line "Your phone has
asked for calm motion" shows under it. Back → Shop Front.

### 6.14 Piping Lessons (how-to, interactive)
Four lesson plates the player can try on a 6 s practice strip that loops
with no scoring consequences (hand-made practice cakes in
`piping_lessons_screen.dart`, last mark ending at 5.4 s; the bells lesson
swaps the bags at 3.0 s). Each plate has its title (Pink and mint, Cream,
Dots, Bells) and the technique line (copy sheet): Fig. A pink and mint,
Fig. B cream, Fig. C dots, Fig. D bells, plus "Try it on the strip below."
Live feedback: the last grade word pops, with running counts "Neat! n ·
Fine n · Blob n". Previous/next arrows between plates. Nothing is saved.
Back → Back Room. Built with the same thumb pads and frosting painter as
the piping screen.

### 6.15 Privacy Note
The in-game privacy text (`privacyNote` in `privacy_note_screen.dart`,
written for this game from game-make's `IN_APP_PRIVACY.template.md`). No
developer name, company, email, website, address or URL. Sections:
"Nothing leaves the bakery" (no personal information, account, analytics,
tracking or permissions; works offline), "What stays on this phone" (swirls
and best points per order; tips and the Pantry items owned and used; the
window cakes; the Today's Special candle streak and best; Lunch Rush bests
and milestones; ribbons and the Baker's Notebook numbers; which piping
hints and technique cards were seen; the sound, music, vibration and calm
motion choices), "Only here", "Clearing it away" ("Back Room → Wipe the
Counter" clears everything `wipe()` clears and keeps the four settings;
clearing the app's storage or uninstalling removes everything), "Young
bakers" (not directed at children under 13; no data from anyone) and
"Questions" (use the developer's contact details on the Google Play
listing).

### 6.16 Wipe the Counter (confirm dialog)
A plate dialog titled "Wipe the counter?" with the body "This clears every
cake, swirl, tip, ribbon and window cake on this phone. It can't be
undone." Buttons **Wipe It** (secondary, caramel) and **Keep Everything**
(the cherry primary and the default; tapping the scrim or Android back
also keeps). Wipe It clears everything except the four settings (orders,
tips, Pantry items back to the free defaults, window, Special and Lunch
Rush state, ribbons, Notebook, `coachDone`, `techSeen`), then the app
returns to a fresh Shop Front (the route stack is cleared).

## 7. Screen flow

```mermaid
flowchart TD
  S[Splash] --> H[Shop Front]
  H --> OB[Order Books] --> OC[Order Card] --> P[Piping]
  OC --> OB
  P -->|pause| WB[Whisk Break]
  WB -->|Carry On| P
  WB -->|Start Over| P
  WB -->|Back to the Shop| H
  WB -->|Back to the Shop, Lunch Rush| CT
  P -->|served| OU[Order Up!]
  P -->|slumped / refused| CS[Cake Slumped / Order Refused]
  OU -->|Next Order| OC
  OU -->|Back to the Books, order 46| OB
  OU -->|Pipe Again| P
  OU -->|Shop Front| H
  CS -->|Try Again| P
  CS -->|Order Card| OC
  CS -->|Shop Front| H
  H --> TS[Today's Special card] --> P
  TS --> H
  H --> RH[Lunch Rush card] --> P
  RH --> H
  P -->|clock out| CT[Closing Time]
  CT -->|Rush Again| P
  CT -->|Shop Front| H
  H --> W[The Window] --> H
  H --> PA[The Pantry] --> H
  H --> R[Ribbons] --> H
  H --> BR[Back Room] --> H
  BR --> L[Piping Lessons] --> BR
  BR --> PN[Privacy Note] --> BR
  BR --> WC[Wipe the Counter dialog]
  WC -->|Keep Everything| BR
  WC -->|Wipe It| H
```

Today's Special and Lunch Rush use the same Order Card screen in a mode
variant (title, sketch for the Special / rules + best for Lunch Rush).
Results replace the Piping route (no stacking); Android back on a result
goes where its secondary action goes (Order Up of an order → Order Books;
Order Up of the Special → Shop Front; Cake Slumped → Order Card; Closing
Time → Shop Front). Leaving a result for Order Books, an Order Card or the
Shop Front pops back to that screen if it is in the stack (else pushes
it) and restarts the shop music loop; Next Order opens the next Order Card
above Order Books. Android back during a run opens the Whisk Break.

## 8. Tips and the Pantry

**Earning tips**
- Order served: `5 × swirls` + `3 × golden cherries piped Neat` +
  `10` the first time the order is served.
- Today's Special: `5 × swirls` + golden as above, and `+15` on the first
  serve of each date.
- Lunch Rush: `2` per served cake + `3` per golden cherry piped Neat in
  any counted cake + milestones (§5.2).
- Refused, slumped and abandoned cakes pay nothing.

**Pantry items** (id, name, price; the first of each category is owned and
equipped from the start):

| Category | Items |
|---|---|
| Piping Tips (how piped frosting is drawn) | `tip_round` Round Tip (free), `tip_star` Star Tip 60, `tip_petal` Petal Tip 120, `tip_ruffle` Ruffle Tip 180, `tip_basket` Basket Weave 260, `tip_leaf` Leaf Tip 340 |
| Cake Stands | `stand_plate` Plain Plate (free), `stand_glass` Glass Dome Stand 80, `stand_tiered` Tiered Wire Stand 150, `stand_gilded` Gilded Pedestal 280 |
| Sprinkles (Neat burst + Sugar Rush border) | `spr_hundreds` Hundreds & Thousands (free), `spr_stars` Sugar Stars 70, `spr_hearts` Candy Hearts 130, `spr_pearls` Sugar Pearls 220 |
| Awnings (Shop Front awning pattern) | `awn_pink` Pink Stripe (free), `awn_mint` Mint Stripe 50, `awn_cocoa` Cocoa Scallop 110, `awn_lemon` Lemon Gingham 200 |

18 items; 14 to buy, 2,250 tips total (roughly the whole campaign at 2–3
swirls plus a few weeks of Specials).

## 9. Ribbons (24) and the Baker's Notebook

| id | Ribbon | How | Art |
|---|---|---|---|
| first_slice | First Slice | Serve any order | pink |
| neat_hand | Neat Hand | Earn 3 swirls on any order | pink |
| book1 | Birthday Baker | Serve every order in Birthday Counter | mint |
| book2 | Wedding Planner | Serve every order in Wedding Tiers | mint |
| book3 | Carnival Cook | Serve every order in Carnival Stall | mint |
| book4 | Grand Finalist | Serve every order in Grand Bake Show | mint |
| all3_book1 | Perfect Party | 3 swirls on every Birthday Counter order | gold |
| all3_all | Master Piper | 3 swirls on all 46 orders | gold |
| sugar1 | Sugar Rush! | Trigger a Sugar Rush | pink |
| sugar3 | Sugar Spree | Trigger 3 Sugar Rushes in one order or Special cake | gold |
| flow30 | Steady Flow | Reach Flow ×30 | pink |
| flawless | Flawless Finish | Finish an order or Special cake with every mark Neat and no smudges | gold |
| cherry10 | Cherry Picker | Pipe 10 golden cherries Neat | cocoa |
| cherry50 | Orchard of Cherries | Pipe 50 golden cherries Neat | gold |
| rush10 | Brunch Crowd | Serve 10 cakes in one Lunch Rush | cocoa |
| rush25 | Teatime Crowd | Serve 25 cakes in one Lunch Rush | cocoa |
| rush40 | Midnight Crowd | Serve 40 cakes in one Lunch Rush | gold |
| special1 | Daily Bread | Serve a Today's Special | mint |
| streak3 | Three Candles | Reach a 3-day candle streak | cocoa |
| streak7 | A Week of Candles | Reach a 7-day candle streak | gold |
| window12 | Window Dresser | Have 12 cakes in the window | mint |
| shop3 | Pantry Regular | Buy 3 Pantry items | cocoa |
| shop_all | Fully Stocked | Own every Pantry item | gold |
| cakes100 | Hundred Cakes | Serve 100 cakes in total | gold |

The "Art" column is the ribbon image (`ribbon_<colour>.png`). Cherry and
cake counts are lifetime, across all modes. The judge
(`judgeRibbons` in `lib/data/ribbon_judge.dart`) runs after every recorded
result and every Pantry buy. `sugar3` and `flawless` are judged on single
campaign and Today's Special cakes only (not on Lunch Rush cakes); the
rush ribbons use the best cakes ever served in one run. "Flawless" means
served with no Fine, Blob or Smudge.

**Baker's Notebook** (stats), rows in this order: Cakes served (all
modes), Swirls ("{got} / 138"), Neat marks (all modes, Lunch Rush
included via `RushSummary.neat`), Golden cherries, Longest flow, Sugar Rushes, Lunch
Rush best ("{n} cakes · {points}"), Longest streak ("{n} candles"), Tips
earned (lifetime), Minutes piping (saved as seconds, shown as whole
minutes rounded down). Neat marks, cherries, Sugar Rushes, longest flow and
time count every finished cake (served, refused or slumped; a campaign or
Special cake left from the Whisk Break records nothing); cakes served
counts served cakes only. (In code the stats class is `Tally`; the word "Tally"
never appears on screen.)

## 10. Saved data (`shared_preferences`, all local)

| Key | Type | Notes |
|---|---|---|
| `v` | int | schema version, 1 |
| `orders` | JSON map `"n" → {stars, best}` | campaign results (`stars` = swirls 0–3) |
| `tips` | int | current tips |
| `owned` | JSON list of item ids | Pantry |
| `equipped` | JSON map category → id | |
| `window` | JSON list of `{id, title, mode, date, stars, points, runs:[[t0,t1,f],…], endTime, stand, tip}` | newest first, max 30, rules in §6.10 |
| `special` | JSON `{lastServed: "yyyy-mm-dd", streak, bestStreak, day: "yyyy-mm-dd", dayBest, dayStars, paidToday}` | rules in §5.1 |
| `rush` | JSON `{bestCakes, bestPoints, milestones:[5,10,…]}` | `milestones` = paid once ever |
| `ribbons` | JSON list of ids | |
| `ribbonsSeen` | int | count seen on the hub (for the "new" tag) |
| `stats` | JSON map `{cakesServed, neatMarks, goldenCherries, longestFlow, sugarRushes, longestStreak, tipsEarned, secondsPiping, itemsBought}` | Baker's Notebook values (`Tally`); `itemsBought` feeds the Pantry Regular ribbon |
| `coachDone`, `techSeen` | bool, JSON list of [1,10,21,33] | |
| `sound`, `music`, `vibration`, `calmMotion` | bool | settings (kept by Wipe the Counter) |

Per-visit state (memory only): the current run, the Lunch Rush run, the
Shop Front animation state.

**Pause and resume**: see 6.6. `AppLifecycleState.paused/inactive/hidden`
during a run → Whisk Break. Progress is saved immediately when a result is
recorded. Wipe the Counter removes every key except the four settings and
rewrites `v`.

## 11. Copy sheet

| String | Where / job |
|---|---|
| Swirl Hour | Game name, splash, app label |
| Fig. 1 | Splash caption |
| Sprinkleforge Bakery | Shop sign |
| Order Books | Hub door plate, Order Books title |
| Next: {n} · {title} | Hub door plate subline |
| All orders served | Hub door plate subline after order 46 |
| {got} / 138 | Swirl total on the door plate |
| Today's Special | Chalkboard (as "Today's\nSpecial", two lines), Special card title |
| Piped today | Chalkboard after today's serve (with a check icon, never a ✓ glyph) |
| 1 candle / {n} candles | Streak on the chalkboard |
| Opens after\norder 5 / Opens after\norder 9 | Locked Special (chalkboard) / Lunch Rush (bell tag), two lines with a padlock icon |
| Lunch Rush | Service bell, Rush card title |
| Best: 1 cake / Best: {n} cakes | Rush best on the bell tag (once > 0) and Rush card |
| Points {n} | Rush card best points |
| 0:30 | Rush card starting clock |
| new | Tag on the ribbon board |
| {n}/24 | Ribbons earned on the ribbon board and beside the Ribbons title |
| 1 tip / {n} tips | Tip jar label on the counter strip; Pantry tips count |
| The Back Room | Apron hook label on the counter strip |
| The Window | Window title (and the full view's title) |
| 1 cake / {n} cakes | Window count beside the title |
| {i} / {n} | Window full view position |
| Points | Window full view label |
| {d} {Mon} {yyyy} | Window full view date (e.g. 4 Dec 2026) |
| The Pantry | Shop title |
| Ribbons / Baker's Notebook | Ribbons screen tabs |
| The Back Room | Settings title |
| Fig. {n} · {title} | Order plate |
| {got}/{total} | Swirls in a book (book tab) |
| Opens after order {n} | Locked book tab |
| pipe here | Dotted arrow at the next order |
| for {customer} | Order Card customer line |
| Fig. {n} · {title} | Order Card title line |
| Pink / Mint / Cream / Dots / Bells / Golden cherries | Order Card feature swatches (Semantics) |
| Sketch of the cake | Order Card sketch (Semantics) |
| ~{s} s | Order Card length |
| Best: {points} | Order Card best score |
| Today's best: {points} | Special card |
| {n} of 3 swirls | Semantics for every swirl row |
| Start Piping | Begin a run |
| Got it | Close technique plate |
| Fig. A · Left thumb pink, right thumb mint. Lift between marks. | Technique 1, Lessons plate A |
| Fig. B · Both thumbs together pipe cream. | Technique 2, Lessons plate B |
| Fig. C · Dots are quick taps. Hold too long and you smudge. | Technique 3, Lessons plate C |
| Fig. D · When the bell rings, your bags swap sides. | Technique 4, Lessons plate D |
| Pink and mint / Cream / Dots / Bells | Piping Lessons plate titles (before the Fig. line) |
| Try it on the strip below. | Piping Lessons hint |
| Previous lesson / Next lesson | Piping Lessons arrows (Semantics) |
| Hold your left thumb for pink | Coach: first pink mark |
| Right thumb for mint | Coach: first mint mark |
| Lift between marks | Coach: first gap |
| Neat! / Fine / Blob / Smudge | Grade pop-ups |
| Neat! {n} · Fine {n} · Blob {n} | Piping Lessons running counts |
| Left thumb, {frosting} / Right thumb, {frosting} | Pad hints (Semantics) |
| Cake progress / {n} points / Slump meter, {n} of {limit} slices crumbled / Clock {m}:{ss} / Sugar Rush, {n} of 8 | HUD (Semantics) |
| Flow ×{n} | Flow counter |
| Sugar Rush! | Sugar Rush banner |
| {m}:{ss} | Lunch Rush clock (e.g. 0:23) |
| +{s} s | Time added (one decimal, e.g. +7.4 s) |
| 1 cake / {n} cakes | Cakes served beside the clock |
| Whisk Break | Pause title |
| Carry On / Start Over / Back to the Shop | Pause buttons |
| Leave this cake? It won't count. / Stay / Leave | Leave confirm |
| 3 / 2 / 1 / Ready | Resume countdown; Ready with calm motion |
| Order Up! | Win title |
| New best! | Best score |
| Off to the window! | Cake saved to the window |
| Accuracy / Points / Longest flow / Neat marks / Golden cherries / Tips | Results plate labels |
| ×{n} | Longest flow value |
| 1 swirl / {n} swirls · 1 golden cherry / {n} golden cherries · First serve · First serve today · 1 cake / {n} cakes | Tip breakdown lines (each with "+{n} tips") |
| Next Order / Pipe Again / Shop Front / Back to the Books | Win buttons |
| Streak: 1 candle! / Streak: {n} candles! | Special win |
| +1 tip / +{n} tips | Tips gained |
| Cake Slumped / Order Refused | Lose titles |
| Lift your thumb in the gaps / Dots are quick taps / Watch the bell: the bags swap sides / Follow the dotted marks from edge to edge | Lose hints |
| Try Again / Order Card | Lose buttons |
| Accuracy {n}% | Lose screen, under the hint |
| Closing Time | Rush result |
| Cakes served / Sugar Rushes | Rush results labels |
| Open / Closed | Closing Time sign (Semantics) |
| Milestones | Closing Time list label |
| {n} cakes · +{t} tips / {n} cakes · reached | Closing Time milestone line (first time / repeat) |
| Rush Again | Rush result button |
| Beat the clock: every cake you serve buys time. The cakes get faster. | Rush card rules |
| One new cake every day. Pipe it on days in a row to light candles. | Special card rules |
| Serve a cake with two swirls to fill the window. | Window empty |
| Piping Tips / Cake Stands / Sprinkles / Awnings | Pantry tabs |
| Buy / Equip / Equipped | Pantry item states |
| Buy {item} for {n} tips? / Yes / Not yet | Buy confirm |
| Need 1 more tip / Need {n} more tips | Can't afford |
| 1 tip / {n} tips | Pantry item price |
| Sound / Music / Vibration / Calm motion | Settings |
| ON / OFF | Back Room toggle tags |
| Your phone has asked for calm motion | Back Room, under Calm motion when the system's reduce-motion flag locks it ON |
| Previous cake / Next cake | Window full view edge arrows (Semantics) |
| OPEN | Closing Time sign, front face before it flips to CLOSED |
| Piping Lessons | How-to |
| Privacy Note | Privacy screen |
| Wipe the Counter | Reset |
| Wipe the counter? This clears every cake, swirl, tip, ribbon and window cake on this phone. It can't be undone. | Reset dialog |
| Keep Everything / Wipe It | Reset buttons |
| Swirl Hour. Tap to skip | Splash (Semantics only) |
| The Window, 1 cake / The Window, {n} cakes | Hub Semantics: window |
| Today's Special, {n} candle streak / Today's Special, opens after order 5 | Hub Semantics: chalkboard (add ", piped today" when served) |
| Order Books, next order {n} / Order Books, all orders served | Hub Semantics: door |
| Lunch Rush, best {n} cakes / Lunch Rush, opens after order 9 | Hub Semantics: bell |
| Tip jar, {n} tips | Hub Semantics: tip jar (opens the Pantry) |
| Ribbon board, {n} of 24 ribbons | Hub Semantics: ribbon board |
| Apron hook, the Back Room | Hub Semantics: apron hook |
| new | After a ribbon's name on the Ribbons tab, for ribbons earned since the last visit |
| Fig. 1 · Baker's Notebook | Notebook plate title |
| Nothing leaves the bakery / What stays on this phone / Only here / Clearing it away / Young bakers / Questions | Privacy Note headings (full text in `privacy_note_screen.dart`) |
| Ribbon names and descriptions | §9 table |
| Item names | §8 table |
| Order titles and customers | §4 list |
| Notebook labels: Cakes served · Swirls · Neat marks · Golden cherries · Longest flow · Sugar Rushes · Lunch Rush best · Longest streak · Tips earned · Minutes piping | Baker's Notebook |

Singular forms: every count string uses the singular form at 1 ("1 candle",
"1 cake", "1 tip", "1 more tip", "1 minute").

Banned words in the UI: Play, Settings, Level, Game Over, Shop (alone),
Achievements, Coins, Score (alone), Menu, Home, Tally.
