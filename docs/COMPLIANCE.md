# Swirl Hour — Play compliance

Audited 2026-12-05 (game-launch Stage 2): all code in `lib/`, every image in
`assets/art/` and `assets/icon/` (60 art PNGs checked on
`tool/out/contact_sheet.png`, plus the launcher icon, store icon and feature
graphic; the redrawn `store/feature-graphic.png` was re-checked on
2026-12-05 and shows only a cake on a turntable, two piping bags, a golden
cherry, stars, swirls and the "Swirl Hour" logo (plus the manual's corner
registration marks), so every answer below stays NO), every sound in `assets/sfx/` (by its recipe in `tool/make_sfx.py`),
the art scripts `tool/make_art.py` and `tool/make_store_art.py`, every UI
string (the GDD §11 copy sheet, `lib/` string literals, order titles,
customers, ribbons, Pantry items, Privacy Note), `pubspec.yaml` and the
Android manifests. Every answer is **NO**.

| # | Question | Answer | Design reason (game-make) | Audit evidence (where checked) |
|---|---|---|---|---|
| 1 | Violence, blood or gore? | **NO** | Nothing is hurt. Failure is a cake that slumps softly into a heap (no splatter, no breaking, no knives). | `cake_strip.dart` slump = two swings + a soft squash; `slumped_cake.png` is a sagging sponge with a small flag; `slump.wav` is a "gentle descending wah-wah" (`make_sfx.py`). Word scan of `lib/` and `tool/` for blood, kill, death, knife, gun, weapon: no hits. |
| 2 | Scary or horrifying images or sounds? | **NO** | Cheerful bakery, friendly animal customers, soft sounds. The slump sound is a gentle "wah-wah". | Contact sheet: wren, swans, parrot, tortoise portraits all smiling; warm paper palette. All 26 WAVs are marimba/glass/bell/pluck recipes normalised to -3 dBFS with soft fades; music loops are 112/132 BPM major-key swing. No sudden loud stingers, no clowns, no dark scenes. |
| 3 | Sexual content, suggestiveness, nudity or revealing attire? | **NO** | Customers are cartoon animals in everyday clothes (bow tie, apron); wedding orders show only cakes and names. | Portraits `customer_book1..4.png` (party hat, top hat/bow on swans, straw hat, monocle and bow tie). Wedding book shows two swans with a heart only; no kissing. Text scan for kiss/sexy/nude: no hits. |
| 4 | Gambling, real, simulated or themed? | **NO** | No random rewards at all: tips come from fixed formulas, Pantry prices are fixed, no wheels, boxes, dice or slot visuals. Lunch Rush is a skill clock. | `progress_store.dart` tips = fixed lines (5×swirls, 3×golden, +10/+15, 2/cake, fixed milestones); `pantry_catalog.dart` fixed prices, direct buy. The seeded RNG (`engine/rng.dart`) only composes cake patterns, never rewards. No dice/slot/wheel/mystery art; "Ferris Wheel Fairy Cake" and "Hook-a-Duck Sponge" are cake names only. |
| 5 | Offensive language? | **NO** | All copy is in the GDD copy sheet and reviewed; bakery words only. | Copy scan test (`test/flow/screens_test.dart`) plus a manual read of every literal in `lib/`, `orderTitles`, customers, `ribbonDefs`, `pantryItems` and `privacyNote`. Nothing offensive. |
| 6 | Drugs, alcohol or tobacco? | **NO** | Cakes, frosting, tea. No rum cakes, liqueurs, champagne toasts or "boozy" wording; the teapot holds tea. The 3-Sugar-Rush ribbon is "Sugar Spree" (not "Sugar High"); no customer name echoes a drunk literary character. | Scan for beer, wine, rum, champagne, drunk, cigar, smoke, potion, tavern, drug: no hits. `teapot.png` is a teapot with steam; no glasses, bottles or pipes (tobacco) in any art. |
| 7 | Crude humour about bodily functions? | **NO** | "Blob" and "Smudge" are frosting terms; no toilet or body humour. Order 12 is "The Badgers' Big Day" (an earlier title echoed a crude meme). | Scan for toilet, poop, fart, burp, vomit: no hits. `blob.wav` = "low bloop", `smudge.wav` = "soft squelch" of filtered noise (frosting, not body sounds). |
| 8 | Digital purchases, cash-convertible rewards or NFTs? | **NO** | No billing library, no IAP. Tips are earned only by playing, have no money value and can't leave the game. No coins: tips go in a glass tip jar and `tips.wav` is a glass "plink". | `pubspec.yaml` dependencies: `shared_preferences`, `audioplayers` only (no billing, ads or wallet). Pantry "Buy" spends earned tips; Privacy Note test bans "purchas"/"ads". `tip_jar.png` shows paper slips, no coins or money symbols. |
| 9 | User communication (chat, voice, media sharing)? | **NO** | Single-player offline; no chat, sharing, names or messages. | No share, network or text-input code in `lib/`; no `share_plus`/`url_launcher`/http packages. |
| 10 | Shares precise location? | **NO** | No permissions, no location code. Today's Special uses the device's local date only. | `android/app/src/main/AndroidManifest.xml` declares no `<uses-permission>` (INTERNET only in the debug/profile manifests, for hot reload); no location package; `cakeForDate` reads `DateTime.now()` only. |
| 11 | Nazi symbols or propaganda? | **NO** | No flags or emblems; ribbons are plain award ribbons in pink, mint, gold and cocoa. | Contact sheet: ribbons are rosettes with a swirl; `slump_flag.png` is a plain cocoa pennant with a wave line; no emblems, crosses or uniforms anywhere. |
| 12 | Distorts Korean history or describes anti-national acts? | **NO** | No historical or national content. | No historical, national or political text or art in `lib/`, `assets/` or store art. |
| 13 | Advocates terrorism? | **NO** | No conflict content. | Scan for terror, bomb, attack: no hits; no conflict themes. |
| 14 | Realistic crime descriptions or criminal techniques? | **NO** | No crime content. | Scan for steal, thief, crime, rob: no hits; the Piping Lessons teach frosting only. |

## Fixed during audit

- `lib/screens/privacy_note_screen.dart`: the Wipe the Counter line now
  lists everything `wipe()` clears (cakes, swirls, tips, Pantry items,
  window cakes, streaks, bests, ribbons, the Baker's Notebook and the seen
  hints/technique cards) and says the four settings are kept; the saved-data
  list now includes the seen hints and technique cards. Test updated.
- `lib/audio/haptics.dart`: a comment said "a purchase"; it now says
  "a Pantry buy (earned tips only)" so nothing in the code reads like IAP.

## Notes kept from game-make

Near-misses watched: the carnival book has no clowns (could read as
scary) and no prize games of chance. "Hook-a-Duck Sponge" (order 22) is
only a cake's name: no duck, prize, stall-game or hook art is drawn for it
or anywhere else (its Order Card shows the cake sketch and Coco the
Parrot). The wedding book shows no kissing; no fireworks.

Names reviewed after the plan check: the game is **Swirl Hour** (the old
name was taken on Play; rechecked on Google Play and the web on
2026-12-05: no app or game uses the name); the timed mode is **Lunch Rush**
with ribbons "Brunch Crowd", "Teatime Crowd" and "Midnight Crowd"; the cake
rating is **swirls**; the stats tab is the **Baker's Notebook**; the second
judge is **Mister Maple Tortoise**.

Data: no data collected, no account, no network, no analytics, no
permissions in the release manifest; progress only in local
`shared_preferences`.

Publisher details: `lib/` and `assets/` hold no publisher name, email,
address or URL. "Sprinkleforge Bakery" is the in-game shop name (GDD §1).
The only URLs in `assets/` are the SIL Open Font License header in
`assets/fonts/OFL.txt` (the Baloo 2 font's required licence text).
