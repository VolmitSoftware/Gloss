/// The toggles of an open chest. One keeps what presses made of it until its
/// cell holds something else.
final class ChestToggles {
  final Map<(int, bool), ({Object? holds, bool on})> _states =
      <(int, bool), ({Object? holds, bool on})>{};

  /// [holds] is what the cell shows: the slot itself, or the entry of a list.
  /// One whose condition reads the viewer [changes], so it is asked each time.
  bool resolve(
    int slot,
    Object? holds, {
    required bool listed,
    required bool changes,
    required bool Function() starts,
  }) {
    final ({Object? holds, bool on})? before = _states[(slot, listed)];
    if (before != null && before.holds == holds && !changes) return before.on;
    final bool on = starts();
    _states[(slot, listed)] = (holds: holds, on: on);
    return on;
  }

  bool isOn(int slot, {required bool listed}) =>
      _states[(slot, listed)]?.on ?? false;

  void flip(int slot, {required bool listed}) {
    if (_states[(slot, listed)] case (:final Object? holds, :final bool on)) {
      _states[(slot, listed)] = (holds: holds, on: !on);
    }
  }

  void clear() => _states.clear();
}
