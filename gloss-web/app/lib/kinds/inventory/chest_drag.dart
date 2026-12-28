import 'dart:math' as math;

import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/chest.dart';
import '../../state/notifier.dart';
import 'chest_moves.dart';
import 'chest_window.dart';

/// What the pointer moves in the window of a chest until it lets go: an item,
/// or the lower edge.
final class ChestDrag extends ChangeNotifier {
  int? _from, _to;
  bool _moves = false;

  /// Where the edge was taken, and how many rows there were.
  ({double y, int rows, int fewest})? _edge;
  int _rows = 0;

  bool get moves => _moves;

  /// The slot whose item hangs on the pointer.
  int? get held => _moves ? _from : null;

  /// How many rows the window has meanwhile, or null while they stay.
  int? get rows => _moves && _edge != null ? _rows : null;

  /// Takes what lies under [press], if it can be moved. What a list shows is
  /// placed by the mask of the document, so it stays while a [look] is drawn.
  bool take(
    HudPress press,
    ChestWindow window,
    Map<String, Object?> document, {
    required bool look,
  }) {
    drop();
    if (press.id == HudChest.edge) {
      _edge = (y: press.y, rows: window.rows, fewest: fewestRows(document));
      _rows = window.rows;
      return true;
    }
    final int? slot = HudChest.slotIn(press.id);
    if (slot == null) return false;
    final ChestSlot held = window.slots[slot];
    if (held.body.isEmpty || held.listed && look) return false;
    _from = slot;
    return true;
  }

  void move(HudPress press, ChestWindow window, {required bool look}) {
    if (_edge case (:final double y, :final int rows, :final int fewest)) {
      // The window stands in the middle, so its edge goes half a row.
      final int next = (rows + ((press.y - y) / 9).round()).clamp(
        math.min(fewest, rows),
        6,
      );
      if (_moves && next == _rows) return;
      _rows = next;
    } else if (_from == null) {
      return;
    } else {
      final int? slot = HudChest.slotIn(press.id);
      _to =
          slot == null ||
              slot >= window.slots.length ||
              window.slots[slot].listed && look
          ? null
          : slot;
      if (_moves) return;
    }
    _moves = true;
    notifyListeners();
  }

  /// The two slots that change places, once the pointer lets go.
  (int, int)? get exchange => switch ((held, _to)) {
    (final int from, final int to) when from != to => (from, to),
    _ => null,
  };

  /// Lets go of what it holds. Answers whether it was on its way.
  bool drop() {
    final bool moved = _moves;
    _from = _to = _edge = null;
    _moves = false;
    if (moved) notifyListeners();
    return moved;
  }
}
