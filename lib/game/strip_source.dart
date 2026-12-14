import 'package:flutter/foundation.dart';

import '../engine/model.dart';

/// What the cake strip painter draws: a cake, the current cake time, what
/// has been piped so far and the slump animation progress. It notifies on
/// every frame. Implemented by `RunController` and the Piping Lessons strip.
abstract class StripSource implements Listenable {
  CakeSpec get stripCake;

  /// Cake time at the piping line.
  double get stripTime;
  List<PipedRun> get stripPiped;

  /// 0..1 while the cake slumps, else 0.
  double get stripSlump;
}
