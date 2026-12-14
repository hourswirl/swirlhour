import 'data/progress_store.dart';
import 'engine/model.dart';

/// Route names and argument classes. Final (phase 1).
abstract final class Routes {
  static const splash = '/';
  static const shop = '/shop';
  static const books = '/books';
  static const orderCard = '/order';
  static const pipe = '/pipe';
  static const orderUp = '/order-up';
  static const slumped = '/slumped';
  static const closing = '/closing';
  static const window = '/window';
  static const pantry = '/pantry';
  static const ribbons = '/ribbons';
  static const backRoom = '/back-room';
  static const lessons = '/lessons';
  static const privacy = '/privacy';
}

/// Order Books: optionally open on a book tab (0..3).
class BooksArgs {
  const BooksArgs({this.book});
  final int? book;
}

/// Order Card for a campaign order, Today's Special or Lunch Rush.
class OrderCardArgs {
  const OrderCardArgs.order(int this.order) : mode = PlayMode.order;
  const OrderCardArgs.special() : mode = PlayMode.special, order = null;
  const OrderCardArgs.rush() : mode = PlayMode.rush, order = null;
  final PlayMode mode;
  final int? order;
}

/// Start piping. [day] is the local date for Today's Special.
class PipeArgs {
  const PipeArgs.order(int this.order) : mode = PlayMode.order, day = null;
  const PipeArgs.special(DateTime this.day) : mode = PlayMode.special, order = null;
  const PipeArgs.rush() : mode = PlayMode.rush, order = null, day = null;
  final PlayMode mode;
  final int? order;
  final DateTime? day;
}

/// Order Up! (served) for an order or Today's Special.
class OrderUpArgs {
  const OrderUpArgs({required this.mode, this.order, this.day, required this.title, required this.result, required this.report});
  final PlayMode mode;
  final int? order;
  final DateTime? day;
  final String title;
  final RunResult result;
  final ResultReport report;
}

/// Cake Slumped / Order Refused for an order or Today's Special.
class SlumpedArgs {
  const SlumpedArgs({required this.mode, this.order, this.day, required this.title, required this.result});
  final PlayMode mode;
  final int? order;
  final DateTime? day;
  final String title;
  final RunResult result;

  /// Hint cause counts, filled by the run controller.
  bool get slumped => result.end == RunEnd.slumped;
}

/// Closing Time (Lunch Rush result).
class ClosingArgs {
  const ClosingArgs({required this.summary, required this.report, required this.newBestCakes, required this.newBestPoints});
  final RushSummary summary;
  final ResultReport report;
  final bool newBestCakes;
  final bool newBestPoints;
}
