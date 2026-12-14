# Swirl Hour — Design Language

The visual authority for the build. If code and this file disagree, this file
wins (or gets updated on purpose).

## Direction: "The Piping Manual"

Every screen looks like a plate from a cheerful 1950s cake-decorating manual
printed in a few inks on buttercream paper: chocolate linework, numbered
"Fig." captions, dotted guide lines showing where frosting goes, little
arrows and hand-lettered notes, registration marks in the corners. It is
bright and bouncy because the inks are candy pink, mint and cherry, and
because everything that is piped *squishes*. The cultural home is the home
baker's instruction book, not a glossy cake app.

What makes it this game's own:
- **Dotted guides are the design language and the game rule**: the dotted
  outline is literally the mark you must fill. The same dotted stroke marks
  locked items, empty swirl slots and the "pipe here" pointer.
- **Fig. plates** frame content instead of cards: a thin ink rule, a
  "Fig. n" caption set inline at the start of the title line (never as an
  eyebrow above a heading), slightly rotated (±1°) when it sits on a scene.
- **Swirls, not stars**: 0–3 piped swirls rate every cake.

## Palette (every colour has one job)

| Token | Hex | Job |
|---|---|---|
| `paper` | `#FFF4E0` | Background of every screen (buttercream paper) |
| `paperDeep` | `#F8E2BC` | Plates, panels, the counter strip, pressed states |
| `ink` | `#3A2117` | Text, linework, dotted guides, icons (chocolate) |
| `inkSoft` | `#6E4A3A` | Secondary text, captions, disabled icons (≥ 6:1 on paper) |
| `pink` | `#EE6F98` | Pink frosting (always with diagonal stripes) |
| `pinkDeep` | `#B93A64` | Pink outlines and pink text (≥ 4.5:1 on paper) |
| `mint` | `#4FBF9F` | Mint frosting (always with dots) |
| `mintDeep` | `#1F7A60` | Mint outlines, success text, "Neat!" (≥ 4.5:1 on paper) |
| `cream` | `#FFFBF2` | Cream frosting (plain, always with an `ink` outline) |
| `cherry` | `#C9283E` | Primary action buttons (text on it: `cream`, bold) |
| `caramel` | `#B4541F` | Fail: Blob, Smudge, slump, "can't afford", Wipe It (soft, not alarm red). As text: only on `paper` |
| `gold` | `#E3A12B` | The one accent: golden cherries, Sugar Rush, tips, new-best. Fills and icons only, never text |
| `sponge` | `#F1C27A` | Cake body |
| `board` | `#8A5537` | Turntable, stands' wood, shelf edges |

Frosting is never colour alone: pink = 45° stripes (pinkDeep on pink, 6 dp
pitch), mint = dot grid (mintDeep dots, 7 dp pitch), cream = plain with an
ink outline. Grades also differ in word and shape. The calm fail colour is
`caramel`; there is no pure red anywhere.

Contrast checks (text): ink/paper 13.7:1, inkSoft/paper 7.1:1,
pinkDeep/paper 5.0:1, mintDeep/paper 4.8:1, cream/cherry 5.3:1,
caramel/paper 4.6:1 (used bold at ≥ 16 sp).

Contrast rules:
- `caramel` text only on `paper`. Caramel on `paperDeep` is 3.9:1 and
  fails, so on a plate a fail state uses `ink` text with a caramel icon.
- `gold` is never used for text (2.05:1 on paper). Gold moments such as
  "New best!" or tip counts use `ink` text with a gold icon or fill.

## Typography

One family: **Baloo 2** (Google Fonts, OFL), bundled as static TTFs
(Regular 400, SemiBold 600, ExtraBold 800) under `assets/fonts/`, with
`OFL.txt`; licence registered with `LicenseRegistry.addLicense`. Never
fetched at runtime. Its round, slightly bouncy letters read like piped
lettering. Not used by any other game in this folder; never Fredoka or
Inter.

| Style | Size / weight / line height | Use |
|---|---|---|
| `display` | 44 sp / 800 / 1.0, tracking −0.5 | Order Up!, Closing Time, OPEN on the Closing Time sign; Cake Slumped / Order Refused at 40 sp (the splash logo is the `logo.png` art) |
| `title` | 28 sp / 800 / 1.1 | Screen titles, Order Card title |
| `heading` | 20 sp / 800 / 1.2 | Plate titles, section names |
| `body` | 16 sp / 400 / 1.4 | Descriptions, rules, privacy text |
| `caption` | 13 sp / 600 / 1.3 | "Fig. n", captions, small stats (inkSoft) |
| `button` | 18 sp / 800 / 1.0 | Buttons |
| `hud` | 18 sp / 800, tabular figures | Points, flow, clock |
| `clock` | 40 sp / 800, tabular figures | Lunch Rush clock |
| `grade` | 26 sp / 800 | Neat!/Fine/Blob/Smudge pop-ups |

Numbers use `FontFeature.tabularFigures()` everywhere they change.

## Spacing and layout

- Scale (dp): 4, 8, 12, 16, 24, 32, 48. Screen margins 20. Plates have
  16 internal padding. More space above a heading (24) than below (8).
- Safe areas: everything interactive sits inside `SafeArea`; the HUD bar
  starts below the status bar; nothing under the notch or the gesture bar.
- Sizes: designs at 390×844, must hold at 360×640 (labels wrap to 2 lines,
  `maxLines: 2`, never clip) and 430×932.
- Buttons: min height 56, min width 120, radius 16 (a piped-edge outline,
  see UI elements). Tap targets ≥ 48 dp; thumb pads are huge.
- Separation by space and alignment first. No borders on every element, no
  plates inside plates.

## Screen ideas chosen, and why

- **Shop Front: navigation is the storefront scene** (window, chalkboard,
  door, bell, tip jar, ribbon board, apron hook). A bakery is a place you
  walk up to; the scene grows with the player (window cakes, awning, candle
  count). Siblings used hillsides, dials, maps, ledgers and quilts; none used
  a storefront.
- **Order Books: a side rail of cloth tabs + one column of numbered plates**
  (not a grid of tiles), like a manual's index. Reads progress as a
  sequence.
- **Order Card: a tall sketch strip** previewing the whole cake, so the
  player rehearses before the rush.
- **Piping: full-bleed cake, minimal chrome**, thumbs at the bottom, HUD
  pushed to a thin top bar. The eye lives at the piping line.
- **Results: the cake on its stand is the hero**, the results plate is a
  small plate below it.
- **Window: shelves** (3 columns of stands), because the cakes are objects.
- **Pantry: shelves of jars and boxes with category tabs** along the top.
- **Back Room: a pegboard** of toggles hung on hooks (each toggle a hanging
  tag).

## UI elements

- **Primary button**: `cherry` fill, cream ExtraBold label, a piped-edge
  outline (a 2 dp ink stroke drawn as a slightly wavy rounded rect, wave
  amplitude 1 dp) and a soft shadow (offset 0,3, blur 6, ink at 18%).
  Pressed: scales to 0.96 and the shadow shortens. Disabled: paperDeep fill,
  inkSoft label, dotted outline.
- **Secondary button**: paper fill, ink label, 2 dp ink piped-edge outline.
- **Plate**: paperDeep fill, 1.5 dp ink rule, corner registration ticks,
  "Fig. n · Title" header line. Used for order rows, results, dialogs.
- **Dialog**: a single plate centred over a 45% paper scrim (not black),
  title + body + two buttons.
- **Toggles** (Back Room): a hanging tag on a pegboard (paperDeep with
  peg holes) that flips between "ON" (mint fill, dots) and "OFF" (paper,
  dotted outline) with a small swing.
- **Cloth tabs** (Order Books side rail, Pantry and Ribbons top tabs): the
  chosen tab is paper/paperDeep cloth joined to its page; the others are
  quieter.
- **Locked things**: a padlock icon plus "Opens after order N" (two lines
  on the hub: "Opens after / order 5", "Opens after / order 9"); locked
  order plates are a dotted outline with "Fig. N" and a padlock.
- **Swirls** (`lib/widgets/swirls.dart`: `Swirl`, `SwirlPainter`,
  `SwirlRow`): a piped swirl (a ring of 8 beads around a centre bead) in
  pink when earned; a dotted outline circle when not.
- **Icons**: authored in `tool/make_art.py` as one consistent set (ink
  stroke 6 px at 144 px, round caps), files `icon_<name>.png`: whisk, bell,
  padlock, candle, cherry, tipjar, back (back arrow), sound, music,
  vibration, calm (calm motion), lessons, privacy, wipe, ribbon, window,
  clock, thumb (pad hints), check ("Piped today", Equipped), slice_whole
  and slice_crumbled (slump meter). Tinted in code where a colour has a job
  (gold cherry and tip jar, paper on the chalkboard, caramel wipe, the
  frosting colour on the pad hints). No emoji, no stock icon set.
- **HUD**: on a paper strip with a dotted bottom rule; slump meter =
  cake-slice icons (`icon_slice_whole` → `icon_slice_crumbled`).

## Motion rules

Personality: **squishy and springy**: things squash on press and overshoot
a little on arrival, like a piping bag and a soft cake.

| Moment | Motion |
|---|---|
| Button press | scale 1 → 0.96 (80 ms), release overshoot 1.03 → 1 (220 ms, easeOutBack) |
| Screen transition | fade + 6% upward slide, 280 ms, easeOutCubic |
| Bag squeeze | scaleY 0.92 / scaleX 1.04 while held, 70 ms in, 120 ms out |
| Grade pop | rise 24 dp + fade, 600 ms; Neat scales 0.8 → 1.1 → 1 |
| Sugar Rush start | golden sprinkle border wipes in clockwise 400 ms, banner bounces |
| Bag swap | the two bags arc past each other, 600 ms, easeInOutCubic |
| Swirls on results | piped one by one, 350 ms each, 150 ms apart, `swirl.wav` pop |
| Resume countdown | 3-2-1 digits piped in frosting, 1 s each, `countdown_tick.wav` per digit, `countdown_go.wav` on resume |
| Lunch Rush clock, last 5 s | digits pulse 1 → 1.12 → 1 (200 ms) each second, turn caramel, `tick.wav` |
| Slump | cake wobbles (2 swings) then sinks 30% and widens, 900 ms |
| Hub ambient | one 12 s loop: awning sway ±1.5° every 3 s, two steam curls every 3 s, the newest window cake turns once every 6 s (narrows as its side faces out) |
| Hub region press | the same squash as buttons (0.96 / easeOutBack release) |
| Splash | a round nozzle pipes along a looping cursive path over a dotted guide, revealing the logo, then lifts away; "Fig. 1" fades in; 1.6 s total |
| Order Up! cake | slides in from the right onto its stand (0–0.5 s, easeOutBack), turns once (0.4–1.0 s, narrows as its side faces us), then the swirls, then the plate fades in |
| Closing Time sign | OPEN holds, turns over to CLOSED, then a damped swing on its string; 1.3 s |
| Technique plates (Fig. A–D) | looping animated diagrams |
| Back Room tag | flips with two damped swings from the peg, 800 ms (ON swings right, OFF left) |
| Tabs (Pantry, Ribbons) | the chosen cloth slides under the tab, 280 ms; the page cross-fades |
| Window full view | on opening, nudges 40 dp toward the next cake and springs back (once); page turns 280 ms easeOutCubic |
| Lunch Rush "+{s} s" | floats up 24 dp and fades over 1.2 s |

**Calm motion** (and `MediaQuery.disableAnimations`): no ambient loops, no
bag squeeze or overshoot, transitions become 150 ms fades, grade pop-ups
appear and fade without movement, Sugar Rush border appears without the
wipe, the slump is a 300 ms fade to the slumped image
(`slumped_cake.png`), swirls appear together, the resume countdown is
a 1 s "Ready", and the Lunch Rush clock's last 5 s are a colour change
only (digits turn caramel, no pulse; the tick still plays). Also off: the
splash path (the logo fades in), the hub and button press squash, the
Order Up! slide and turn, the Closing Time flip (it shows CLOSED), the Back
Room tag swing, the technique diagrams (a still frame), the tab slide,
the Window nudge and page animation, the
bag-swap arc (bags jump at the bell) and the "+{s} s" rise. When the
system flag forces it, the Back Room shows "Your phone has asked for calm
motion" and the toggle is locked ON. Gameplay scrolling is never reduced
(it's the game).

60 fps budget: the cake strip is one `CustomPainter` in a
`RepaintBoundary`, driven by a `Ticker`; HUD text rebuilds only when its
values change.

## Art style (generated by `tool/make_art.py`, Pillow)

Flat manual illustration: ink outlines (6–8 px at 1080 width) with flat
fills in the palette, halftone dot shading in `inkSoft` at 12% for shadows,
slight paper grain on backgrounds. No gradients except the soft round
light on the window glass and the gold shine on the gilded stand.

Images to produce (PNG, `assets/art/`):
- `paper_bg.png` 1080×1920 (buttercream grain + corner registration marks)
- `shop_facade.png` 1080×1920 (brick-and-plaster shop front with window
  opening, door frame, counter strip; awning area left empty at the top)
- `awning_pink.png`, `awning_mint.png`, `awning_cocoa.png`,
  `awning_lemon.png` 1080×300 (scalloped awnings)
- `chalkboard.png` 360×420, `service_bell.png` 300×360,
  `tip_jar.png` 220×280, `ribbon_board.png` 300×260, `apron_hook.png`
  200×300, `teapot.png` 220×180, `shelf.png` 1000×80
- `sponge_tile.png` 512×512 (seamless vertical sponge texture),
  `turntable.png` 900×180
- `bag_left.png`, `bag_right.png` 260×420 (piping bags, white-ish canvas;
  the frosting colour/pattern is drawn in code inside the bag window)
- `nozzle_round.png`, `nozzle_star.png`, `nozzle_petal.png`,
  `nozzle_ruffle.png`, `nozzle_basket.png`, `nozzle_leaf.png` 96×96
- `stand_plate.png`, `stand_glass.png`, `stand_tiered.png`,
  `stand_gilded.png` 600×300
- `customer_book1.png` (Pip the Wren), `customer_book2.png` (two swans),
  `customer_book3.png` (Coco the Parrot), `customer_book4.png` (Mister
  Maple Tortoise in a judge's bow tie) 400×400. Portraits are per book:
  every Order Card in a book shows its book's portrait, whoever the
  customer line names.
- `ribbon_pink.png`, `ribbon_mint.png`, `ribbon_gold.png`,
  `ribbon_cocoa.png` 200×280 (award ribbons; ribbon images by group)
- `closed_sign.png` 500×300, `slump_flag.png` 120×160
- `slumped_cake.png` 600×600 (a soft, sunk cake on a plain plate: the
  calm-motion still for the slump)
- `logo.png` 1000×420 ("Swirl Hour" piped lettering, pink with cream fill
  and ink outline)
- icons (`icon_<name>.png` 144×144, ink): whisk, bell, padlock, candle,
  cherry, tipjar, back, sound, music, vibration, calm, lessons, privacy,
  wipe, ribbon, window, clock, thumb, check, slice_whole,
  slice_crumbled
- 60 PNGs in all. Contact sheet `tool/out/contact_sheet.png` (not
  shipped).

Drawn in code (crisp at any size): frosting marks and their patterns, piped
frosting in each tip style, dotted guides, swirls, sprinkles, the
technique diagrams, plates and buttons.

**Piping tip styles** (how piped runs are painted): Round = smooth tube
with a highlight line; Star = ridged tube (5 ridges); Petal = overlapping
petal scallops along the run; Ruffle = wavy edge; Basket = woven
over-under hatching; Leaf = chain of leaves. All use the frosting's fill +
pattern + deep outline.

## Sound style (generated by `tool/make_sfx.py`, numpy → WAV 44.1 kHz)

Soft, sugary, a bit cartoon: plucks, pops, bells and squishes; nothing
harsh. Two music loops in a bouncy swing feel.

- `pipe_left.wav`, `pipe_right.wav`, `pipe_cream.wav`: short loopable
  filtered-noise "squish" beds (0.5 s), panned left / right / centre,
  played while bags are held.
- `neat.wav` (bright two-note pluck), `fine.wav` (single soft pluck),
  `blob.wav` (low bloop), `smudge.wav` (soft squelch),
  `bell.wav` (shop bell ding), `sugar_rush.wav` (rising sparkle glissando),
  `cherry.wav` (bright chime), `swirl.wav` (pop), `tips.wav` (a glass
  tip-jar "plink"; never coins), `order_up.wav` (short jaunty fanfare),
  `slump.wav` (descending wobble "wah-wah", gentle), `tick.wav` (wood-block tick), `time_add.wav`
  (upward blip), `closing.wav` (door bell + sign flip), `ui_tap.wav`,
  `unlock.wav`, `buy.wav`, `countdown_tick.wav` (soft wood tick for each
  resume digit), `countdown_go.wav` (bright pluck as the cake moves
  again), `ribbon.wav` (two-note chime when a ribbon is earned),
  `new_best.wav` (short rising sparkle for "New best!").
- `music_shop.wav`: 16-bar loop, ~112 BPM, plucked bass + marimba-like
  lead + brushed hats; `music_rush.wav`: 16-bar loop, ~132 BPM, same
  palette, busier.
- 26 WAVs in `assets/sfx/`; every `Sfx` value maps to
  `assets/sfx/<snake_case>.wav` (`lib/audio/sfx.dart`).
- Where music plays: the shop loop on the Shop Front, Order Books, Order
  Cards and the meta screens; no music during campaign and Today's Special
  runs or on their result screens (the shop loop starts again on leaving
  them); the rush loop during Lunch Rush; silence on Closing Time. The
  Whisk Break pauses the loops; the app going to the background pauses
  everything.

## Launcher icon

Generated by `tool/make_store_art.py` (`assets/icon/app_icon.png` 1024,
`assets/icon/app_icon_foreground.png` for the adaptive icon on `#EE6F98`,
`store/icon-512.png` with `--store`). Background `pink` (#EE6F98) with
darker 45° pink stripes and a soft radial glow behind the motif.
Foreground: the logo lockup. The emblem (a frosted cupcake with sprinkles
and a cherry, standing in front of a cream clock face with gold hour marks,
inside a pink scalloped doily) with the beaded "Swirl Hour" name piped
underneath it. The whole lockup sits inside the adaptive icon's safe circle.
The same lockup is `assets/art/logo.png` (1000×860, `tool/make_art.py`
`logo()`), used on the splash and the feature graphic. The web icons (`web/icons/Icon-192.png`,
`Icon-512.png`, `Icon-maskable-192.png`, `Icon-maskable-512.png`) and
`web/favicon.png` are the same game icon, resized.

## Bans (fix on sight)

- Gradients that aren't light, glass or metal; gradient text; neon glow.
- Borders on everything, plates inside plates, centred stacks of identical
  pill buttons, glassmorphism, drop-shadow soup, hard offset block
  shadows.
- Emoji or Unicode glyphs as icons (✓ in copy is drawn as an icon, not a
  glyph); stock icon sets.
- Eyebrow/kicker labels above headings; section numbers. ("Fig. n" sits
  inline at the start of a title line.)
- Any colour without a job; pure red; grey text on coloured surfaces.
- The same layout as a sibling game (no hillside, dial, map or quilt hub).
- Generic words: Play, Settings, Level, Game Over, Menu, Home, Achievements,
  Coins, Tally. The rating is "swirls", never "stars" or "rosettes".
