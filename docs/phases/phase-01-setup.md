# Phase 01 — Setup and shell

- **Status:** done (shell + APIs written in Stage 4; API block below added
  after the plan review)
- **Depends on:** none
- **Can run in parallel with:** none

## What
The Flutter project `swirl_hour` (applicationId `com.sprinkleforge.frosting`),
Android config, bundled Baloo 2 font, theme tokens, routes with argument
classes, `pubspec.yaml` with every dependency and asset folder, and
**every shared file with its final public API** (stubs where the behaviour
belongs to a later phase), plus placeholder screens.

## Why now
Every later phase codes against these names; fixing them first lets
waves A and B run in parallel without colliding.

## Scope (build only this)
- `flutter create --org com.sprinkleforge --project-name swirl_hour --platforms android,web .`
  then set applicationId/namespace/Kotlin path to `com.sprinkleforge.frosting`,
  label "Swirl Hour", portrait lock + `uses-feature required=false`, Android
  files matched to the current template, `debugShowCheckedModeBanner: false`.
- `pubspec.yaml` (owned by this phase): `shared_preferences`,
  `audioplayers`, `flutter_launcher_icons` (dev), the asset folders
  `assets/art/`, `assets/sfx/`, `assets/icon/`, the Baloo2 font family, and
  the `flutter_launcher_icons` block (which phase 7 may tune). No other
  phase edits `pubspec.yaml`.
- `assets/fonts/Baloo2-{Regular,SemiBold,ExtraBold}.ttf` + `OFL.txt`,
  licence registered in `main.dart`.
- `lib/theme/palette.dart`, `type.dart`, `theme.dart`, `motion.dart`.
- `lib/routes.dart`: route names and argument classes (API below).
- `lib/engine/model.dart` (final), `rules.dart` (constants), stubs of
  `rng.dart`, `composer.dart`, `scorer.dart`, `run.dart`, `rush.dart`,
  `orders.dart` with final signatures.
- `lib/data/progress_store.dart`, `store_scope.dart`, `pantry_catalog.dart`,
  `ribbon_defs.dart`: final signatures, stub bodies (catalog and ribbon
  tables are already real).
- `lib/audio/sfx.dart`, `lib/audio/haptics.dart`: final API, silent stubs.
- `lib/widgets/plate.dart`, `buttons.dart`, `swirls.dart`, `dotted.dart`,
  `icon_img.dart`: working basic versions; `frosting_painter.dart`: API with
  simple rectangle drawing (phase 4 makes it real); `wipe_dialog.dart`
  stub (phase 6).
- Placeholder screens for every route.

## Out of scope
Real engine logic, persistence logic, real art, real screens.

## Public API (fixed)

Copied from the code. Later phases code against exactly these names. A
line marked **to add in phase N** is not in the code yet; phase N adds it
(and only phase N). Everything else may not be renamed.

### `lib/engine/model.dart`
```dart
enum Frosting { none, pink, mint, cream }        // index = prototype code 0..3
enum MarkKind { band, dot }
class Mark { const Mark(double t0, double t1, Frosting frosting, MarkKind kind, bool golden);
  final double t0, t1; final Frosting frosting; final MarkKind kind; final bool golden;
  double get length; }
class Dials { const Dials({required double length, required double bandMin, required double bandMax,
  required double gapMin, required double gapMax, required double dot, required double cream,
  required double golden, required double joined, required int swaps, required double ramp});
  // fields final, same names; prototype keys band_min → bandMin etc.
  Dials copyWith({double? length, double? bandMin, double? bandMax, double? gapMin, double? gapMax}); }
class CakeSpec { const CakeSpec({required List<Mark> marks, required List<double> bells,
  required double length, required double ramp});
  double get endTime;                            // last t1 + 0.6 (0.6 if no marks)
}
enum Grade { neat, fine, blob, smudge }
class GradeEvent { const GradeEvent({required Grade grade, required double time,
  required int markIndex /* -1 = gap */, required bool golden, required int points}); }
class PipedRun { const PipedRun(double t0, double t1, Frosting frosting);
  List<num> toJson();                            // [t0, t1, frosting.index]
  static PipedRun fromJson(List<dynamic> j); }
enum RunEnd { served, refused, slumped, abandoned }
enum PlayMode { order, special, rush }
class RunResult { const RunResult({required RunEnd end, required int stars /* swirls 0..3 */,
  required double accuracy, required int points, required int neat, required int fine,
  required int blobs, required int smudges, required int longestFlow, required int sugarRushes,
  required int goldenNeat, required List<PipedRun> piped, required double duration,
  required double endTime});
  bool get served; bool get flawless; }
class RushSummary { const RushSummary({required int served, required int points,
  required int longestFlow, required int sugarRushes, required int goldenNeat,
  required List<int> milestones /* reached this run */, required double seconds}); }
```
- **To add in phase 2:** `RunResult.dotBlobs` (Blobs on dot marks) and
  `RunResult.bellSlips` (slips within 1.2 s after a bell), both `int`, for
  the Cake Slumped hint (GDD §6.8). Add them as named parameters with
  default `0` so existing calls still compile.

### `lib/engine/rules.dart` — `abstract final class Rules`
`grace 0.09`, `dotCore 0.06`, `perfectCov 0.90`, `goodCov 0.60`,
`smearOk 0.06`, `star3 0.94`, `star2 0.80`, `star1 0.62`, `slumpShare 0.22`,
`slumpMin 4`, `sugarRushStreak 8`, `sugarRushSeconds 6.0`, `leadIn 1.6`,
`bellRest 1.0`, `dotLength 0.16`, `finishDelay 0.6`, `sampleRate 120.0`,
`neatPoints 100`, `finePoints 50`, `smudgePoints -25`, `goldenBonus 150`,
`flowStep 0.05`, `flowCap 20`, `rushStartClock 30.0`, `rushHandOff 0.8`,
`rushBaseSeconds`, `rushAccSeconds 9.0`,
`rushMilestones [5,10,15,20,30,40,50]`,
`rushMilestoneTips [10,15,20,25,35,45,60]`, `scrollDpPerSecond 200.0`.
- **To change in phase 2:** `rushBaseSeconds` from `1.0` to **`1.75`**
  (GDD §5.2, re-measured).
- **To add in phase 2:** `slumpAnim = 0.9`, `rushSpeedStep = 0.045`,
  `rushSpeedCap = 1.9`, `rushGapMinFloor = 0.22`, `rushGapMaxFloor = 0.3`,
  `seedBumpStep = 104729`.

### `lib/engine/rng.dart`
```dart
class Mulberry32 { Mulberry32(int seed); double next(); double range(double lo, double hi);
  bool chance(double p); }
int imul32(int a, int b);                        // low 32 bits, 16-bit halves
```

### `lib/engine/composer.dart`, `scorer.dart`
```dart
CakeSpec compose(int seed, Dials d);
RunResult scoreRecording(CakeSpec cake, List<PipedRun> piped);
int starsFor(double accuracy);                   // swirls for an accuracy
int slumpLimit(int markCount);
```

### `lib/engine/orders.dart`
```dart
class BookInfo { const BookInfo({required int index, required String name, required int first,
  required int last, required String figure, required String technique, required String portrait});
  int get count; }
class OrderInfo { const OrderInfo({required int number, required int book, required String title,
  required String customer}); }
const int orderCount = 46;
List<BookInfo> get books;  List<OrderInfo> get orders;
OrderInfo orderInfo(int number);  BookInfo bookOf(int number);
Dials dialsForOrder(int number);
int orderSeed(int number);
CakeSpec cakeForOrder(int number);
int dailySeed(DateTime day);  Dials get dailyDials;  CakeSpec cakeForDate(DateTime day);
Dials rushDials(int k);  CakeSpec cakeForRush(int runSeed, int k);
```
- **To change in phase 2:** `orderSeed(n)` is today `1000 + n*7919`. It
  becomes `1000 + n*7919 + seedBump[n - 1]*104729` with
  **to add in phase 2:** `const List<int> seedBump` (46 entries, GDD §3,
  `fixtures.json` `seedBump`). `dailySeed` uses `imul32(ymd, 2654435761)`.

### `lib/engine/run.dart` — `class PipingRun`
```dart
PipingRun(CakeSpec cake, {int initialFlow = 0, int initialStreak = 0, double initialSugarRush = 0});
final CakeSpec cake;  double time;  int flow, longestFlow, streak;  double sugarRushLeft;
int sugarRushes, points, slips, neat, fine, blobs, smudges, goldenNeat;
bool get sugarRush;  int get slumpAt;  bool get finished;  bool get slumped;
bool swappedAt(double t);  Frosting get leftColour;  Frosting get rightColour;
Frosting get currentFrosting;
void setPads({required bool left, required bool right});
List<GradeEvent> advance(double dt);             // caller caps dt at 1/30
List<PipedRun> get piped;
RunResult result({bool abandoned = false});
```
- **To add in phase 2:** `bool get decided` — true once the last mark is
  graded or the cake slumped (Lunch Rush counts a cake at that moment,
  GDD §5.2); `result()` is valid from then on.
- Coach pauses need no API: the controller clamps `dt` so `time` stops
  exactly at the coach point, then stops calling `advance`.

### `lib/engine/rush.dart` — `class RushSession`
```dart
RushSession(int runSeed);
final int runSeed;  double clock /* 30.0 */;  int cakeIndex, served, points;  double elapsed;
final List<int> milestonesReached;
bool get over;
CakeSpec currentCake();
void tick(double dt);                            // lead-in, cake, finish, slump anim, hand-off
double cakeFinished(RunResult r);                // call when the run is decided; returns seconds added
PipingRun nextRun(PipingRun? previous);          // carries flow, streak, Sugar Rush left
RushSummary summary({required int longestFlow, required int sugarRushes, required int goldenNeat});
```

### `lib/data/progress_store.dart`
```dart
class OrderRecord { const OrderRecord({required int stars, required int best}); }
class WindowCake { const WindowCake({required String id, required String title,
  required PlayMode mode, required String date, required int stars, required int points,
  required List<PipedRun> runs, required double endTime, required String stand,
  required String tip}); }
class SpecialState { const SpecialState({required String lastServed, required int streak,
  required int bestStreak, required String day, required int dayBest, required int dayStars,
  required bool paidToday}); bool servedOn(String ymd); }
class RushState { const RushState({required int bestCakes, required int bestPoints,
  required List<int> milestones /* paid once ever */}); }
class Tally { const Tally({required int cakesServed, required int neatMarks,
  required int goldenCherries, required int longestFlow, required int sugarRushes,
  required int longestStreak, required int tipsEarned, required double secondsPiping,
  required int itemsBought}); }   // shown on screen as "Baker's Notebook"
class ResultReport { const ResultReport({int tipsEarned = 0, bool newBest = false,
  bool firstServe = false, bool addedToWindow = false, List<String> newRibbons = const [],
  int streak = 0, List<int> milestones = const [] /* paid for the first time */,
  bool firstSpecialToday = false}); }
class ProgressStore extends ChangeNotifier {
  static Future<ProgressStore> load();  factory ProgressStore.memory();
  bool get sound, music, vibration, calmMotion;
  Future<void> setSound(bool v); setMusic(bool v); setVibration(bool v); setCalmMotion(bool v);
  OrderRecord? order(int number);  int get totalStars;  int get nextOrder /* 47 = all served */;
  bool isOrderOpen(int number);  bool isBookOpen(int bookIndex);  int starsInBook(int bookIndex);
  bool get specialOpen;  bool get rushOpen;  SpecialState get special;  RushState get rush;
  Future<void> refreshStreak(DateTime today);
  int get tips;  Set<String> get owned;  String equipped(PantryCategory c);
  Future<bool> buy(String itemId);  Future<void> equip(String itemId);
  List<WindowCake> get window;  Set<String> get ribbons;  int get unseenRibbons;
  Future<void> markRibbonsSeen();  Tally get tally;
  bool get coachDone;  Future<void> markCoachDone();
  bool techSeen(int orderNumber);  Future<void> markTechSeen(int orderNumber);
  Future<ResultReport> recordOrder(int number, RunResult r, {required DateTime now});
  Future<ResultReport> recordSpecial(DateTime day /* the date the run started */, RunResult r);
  Future<ResultReport> recordRush(RushSummary s);
  Future<void> wipe();                           // keeps the four settings
}
String ymd(DateTime d);                          // yyyy-mm-dd
```

### `lib/data/store_scope.dart`, `pantry_catalog.dart`, `ribbon_defs.dart`
```dart
class StoreScope extends InheritedNotifier<ProgressStore> {
  const StoreScope({Key? key, required ProgressStore store, required Widget child});
  static ProgressStore of(BuildContext c);  static ProgressStore? maybeOf(BuildContext c);
  static ProgressStore read(BuildContext c);    // no subscription
}
enum PantryCategory { tips, stands, sprinkles, awnings }
class PantryItem { const PantryItem(String id, String name, PantryCategory category, int price); }
const List<PantryItem> pantryItems;  PantryItem pantryItem(String id);
const Map<PantryCategory, String> pantryDefaults, pantryTabNames;
class RibbonDef { const RibbonDef(String id, String name, String description, String colour); }
const List<RibbonDef> ribbonDefs;  RibbonDef ribbonDef(String id);
```

### `lib/audio/sfx.dart`, `haptics.dart`
```dart
enum Sfx { neat, fine, blob, smudge, bell, sugarRush, cherry, swirl, tips, orderUp, slump, tick,
  timeAdd, closing, uiTap, unlock, buy }
enum PipeLoop { left, right, cream }
enum MusicTrack { shop, rush }
class Audio { static final Audio instance; static bool disabled; bool soundOn, musicOn;
  Future<void> init(); void play(Sfx s); void setPipeLoop(PipeLoop? loop);
  void music(MusicTrack? track); void pauseAll(); void resumeAll(); }
class Haptics { static bool enabled; static void tap(); static void neat(); static void slip();
  static void heavy(); }
```
- **To add in phase 7:** `Sfx.countdownTick`, `Sfx.countdownGo`,
  `Sfx.ribbon`, `Sfx.newBest` (files `countdown_tick.wav`,
  `countdown_go.wav`, `ribbon.wav`, `new_best.wav`). Phase 7 runs in wave A,
  so phases 4 and 5 can call them. Enum value `x` maps to the file
  `snake_case(x).wav`.

### `lib/routes.dart`
```dart
abstract final class Routes { splash '/', shop '/shop', books '/books', orderCard '/order',
  pipe '/pipe', orderUp '/order-up', slumped '/slumped', closing '/closing', window '/window',
  pantry '/pantry', ribbons '/ribbons', backRoom '/back-room', lessons '/lessons',
  privacy '/privacy' }
class BooksArgs { const BooksArgs({int? book}); }
class OrderCardArgs { const OrderCardArgs.order(int order); const OrderCardArgs.special();
  const OrderCardArgs.rush(); final PlayMode mode; final int? order; }
class PipeArgs { const PipeArgs.order(int order); const PipeArgs.special(DateTime day);
  const PipeArgs.rush(); final PlayMode mode; final int? order; final DateTime? day; }
class OrderUpArgs { const OrderUpArgs({required PlayMode mode, int? order, DateTime? day,
  required String title, required RunResult result, required ResultReport report}); }
class SlumpedArgs { const SlumpedArgs({required PlayMode mode, int? order, DateTime? day,
  required String title, required RunResult result}); bool get slumped; }
class ClosingArgs { const ClosingArgs({required RushSummary summary, required ResultReport report,
  required bool newBestCakes, required bool newBestPoints}); }
```
`app.dart`: `SwirlHourApp({required ProgressStore store, String initialRoute = Routes.splash})`,
`Route<dynamic> onGenerateRoute(RouteSettings s)`.

### Theme (`lib/theme/`)
- `Palette`: `paper`, `paperDeep`, `ink`, `inkSoft`, `pink`, `pinkDeep`,
  `mint`, `mintDeep`, `cream`, `cherry`, `caramel`, `gold`, `sponge`,
  `board` (hex values as DESIGN_LANGUAGE).
- `TypeScale`: `family = 'Baloo2'`, `display`, `title`, `heading`, `body`,
  `caption`, `button`, `hud`, `clock`, `grade` (`TextStyle`s).
- `ThemeData buildTheme()`.
- `motion.dart`: `bool calmMotion(BuildContext context)`;
  `Motion.transition 280 ms`, `calmTransition 150 ms`, `press 80 ms`,
  `release 220 ms`, `gradePop 600 ms`, `bagSwap 600 ms`.

### Widgets (`lib/widgets/`)
```dart
// plate.dart
Plate({Key? key, required Widget child, String? fig, String? title, double tilt = 0,
  EdgeInsets padding = const EdgeInsets.all(16), Color color = Palette.paperDeep});
// buttons.dart
CherryButton({required String label, required VoidCallback? onPressed, String? icon, bool expand = false});
InkButton({required String label, required VoidCallback? onPressed, String? icon, bool expand = false,
  bool danger = false});
PipedButton({required String label, required VoidCallback? onPressed, required Color fill,
  required Color textColor, String? icon, bool expand = false});
IconCircleButton({required String icon, required String label, required VoidCallback onPressed,
  double size = 48});
BackArrow({VoidCallback? onPressed});
// swirls.dart
Swirl({required bool earned, double size = 28, double progress = 1});
SwirlPainter({required bool earned, double progress = 1});
SwirlRow({required int stars, double size = 24, double spacing = 4});   // Semantics "{n} of 3 swirls"
// dotted.dart
void paintDottedPath(Canvas canvas, Path path, {Color color = Palette.ink, double dot = 2.4, double gap = 6});
DottedBox({required Widget child, double radius = 14, Color color = Palette.ink});
DottedRule({Color color = Palette.ink, double height = 6});
// icon_img.dart
IconImg(String name, {double size = 28, Color? color, String? semanticLabel}); // assets/art/icon_<name>.png
const Color iconInk;
// frosting_painter.dart (API fixed here; phase 4 makes it real)
Color frostingColor(Frosting f);  Color frostingDeep(Frosting f);
void paintFrostingFill(Canvas canvas, Rect rect, Frosting f, {double radius = 6});
void paintPipedRun(Canvas canvas, Rect rect, Frosting f, String tip);
void paintMarkGuide(Canvas canvas, Rect rect, Mark mark);
CakeSketch({required CakeSpec cake, double width = 72, double height = 360});
PipedCake({required List<PipedRun> runs, required double endTime, String tip = 'tip_round',
  String stand = 'stand_plate', double height = 220, bool slumped = false});
// wipe_dialog.dart (phase 6 makes it real)
Future<bool> showWipeDialog(BuildContext context);   // true if wiped
```

### Phase 4 internals (not shared, listed so nobody else writes them)
- **To add in phase 4:** `lib/screens/piping/thumb_pads.dart`:
  `ThumbPads({required void Function(bool left, bool right) onChanged,
  bool enabled = true, double zoneShare = 0.42, Widget? child})` with
  `ThumbPadsState.clear()` (Whisk Break). Used by the piping screen and
  Piping Lessons (both phase 4).
- **To add in phase 4:** `lib/game/run_controller.dart`
  (`RunController(PipeArgs args, ProgressStore store, TickerProvider vsync)`),
  `lib/screens/piping/whisk_break.dart`.

## References
- docs/GDD.md §2, §6, §10 · docs/DESIGN_LANGUAGE.md (palette, type, UI elements)
- docs/COMPLIANCE.md — keep every answer NO

## Verify
`flutter analyze` clean; `flutter test` passes the default smoke test
(rewritten to pump the app); `flutter build web` succeeds.

## On completion
Set Status to done with notes; update docs/IMPLEMENTATION_PLAN.md.
