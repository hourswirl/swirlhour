import 'package:flutter/widgets.dart';

import 'progress_store.dart';

/// Gives every screen the one [ProgressStore] and rebuilds on change.
class StoreScope extends InheritedNotifier<ProgressStore> {
  const StoreScope({super.key, required ProgressStore store, required super.child}) : super(notifier: store);

  static ProgressStore of(BuildContext context) {
    final s = maybeOf(context);
    assert(s != null, 'No StoreScope above this context');
    return s!;
  }

  static ProgressStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()?.notifier;

  /// Read without subscribing to changes.
  static ProgressStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
