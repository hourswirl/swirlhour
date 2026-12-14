import 'package:flutter/widgets.dart';

/// The two thumb pads (GDD §2.2): the left and right halves of the bottom
/// [zoneShare] of this widget's box.
///
/// - Multi-touch: a pad is down while at least one pointer that went down
///   on it is still down.
/// - A pointer belongs to the pad it went down on until it lifts, even if it
///   slides across the middle.
/// - A pointer cancel counts as a lift.
/// - Pointers that go down above the zone are ignored (they still reach
///   [child], so buttons up there keep working).
/// - [ThumbPadsState.clear] drops every held pointer: the pads read as
///   lifted, and those pointers do nothing until they lift and press again
///   (Whisk Break).
///
/// [onChanged] is called whenever the left/right state changes. The piping
/// screen stores it and reads it once per frame.
class ThumbPads extends StatefulWidget {
  const ThumbPads({
    super.key,
    required this.onChanged,
    this.enabled = true,
    this.zoneShare = 0.42,
    this.child,
  });

  final void Function(bool left, bool right) onChanged;

  /// While false, new pointers are ignored (pointers already down keep
  /// their pad until they lift).
  final bool enabled;

  /// Share of the height (from the bottom) that belongs to the pads.
  final double zoneShare;
  final Widget? child;

  @override
  State<ThumbPads> createState() => ThumbPadsState();
}

class ThumbPadsState extends State<ThumbPads> {
  /// pointer id -> true for the left pad, false for the right pad.
  final Map<int, bool> _owner = {};

  /// Pointers dropped by [clear]: ignored until they lift.
  final Set<int> _ignored = {};
  bool _left = false, _right = false;

  bool get left => _left;
  bool get right => _right;

  /// Drops every held pointer; the pads read as lifted until a new pointer
  /// goes down.
  void clear() {
    _ignored.addAll(_owner.keys);
    _owner.clear();
    _update();
  }

  @override
  void didUpdateWidget(ThumbPads oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) clear();
  }

  void _update() {
    final l = _owner.containsValue(true);
    final r = _owner.containsValue(false);
    if (l == _left && r == _right) return;
    _left = l;
    _right = r;
    widget.onChanged(l, r);
  }

  void _down(PointerDownEvent e) {
    if (!widget.enabled) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final p = box.globalToLocal(e.position);
    final size = box.size;
    if (p.dy < size.height * (1 - widget.zoneShare)) return;
    _ignored.remove(e.pointer);
    _owner[e.pointer] = p.dx < size.width / 2;
    _update();
  }

  void _up(PointerEvent e) {
    _ignored.remove(e.pointer);
    if (_owner.remove(e.pointer) != null) _update();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _down,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: widget.child ?? const SizedBox.expand(),
      );
}

