import '../state/editor_store.dart';
import '../state/undo_stack.dart' show UndoEntry;

/// Everything that a drag writes, as one step of the history.
final class StoreDrag {
  StoreDrag(this._store) : _before = _store.lastStep {
    _store.beginDrag();
  }

  final EditorStore _store;
  final UndoEntry? _before;

  /// The history is asked, not its length, which stops growing at its limit.
  void end({required bool keeps}) {
    _store.endDrag();
    if (!keeps && !identical(_store.lastStep, _before)) _store.performUndo();
  }
}
