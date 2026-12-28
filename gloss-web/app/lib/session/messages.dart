import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/undo_stack.dart';

/// The short answers to what somebody just did, in the corner of the page.
///
/// ```dart
/// session.messages.undo(huiText('Deleted {name}', {'name': 'Shop'}), putBack);
/// ```
///
/// An answer with the same [slot] takes the place of the one before. What
/// stays true for longer is a matter of `Attention`, not a message.
final class Messages {
  Messages(this.toasts) {
    toasts.addListener(_follow);
  }

  final ToastManager toasts;

  final Map<String, String> _slots = <String, String>{};
  final Set<String> _undoable = <String>{};

  /// What follows once a message has gone without its Undo, by its id.
  final Map<String, void Function()> _whenGone = <String, void Function()>{};

  void _follow() {
    if (_whenGone.isEmpty) return;
    final Set<String> shown = <String>{
      for (final ToastData toast in toasts.toasts) toast.id,
    };
    for (final String id in _whenGone.keys.toList()) {
      if (!shown.contains(id)) _whenGone.remove(id)?.call();
    }
  }

  /// The page closes: nobody presses Undo any more.
  void leave() => _whenGone.keys.toList().forEach(toasts.dismiss);

  void dispose() => toasts.removeListener(_follow);

  String done(String text, {ToastAction? action, String? slot}) => _put(
    slot,
    () => toasts.success(text, duration: _time(action), action: action),
  );

  void note(String text, {ToastAction? action, String? slot}) => _put(
    slot,
    () => toasts.info(text, duration: _time(action), action: action),
  );

  /// Something was done and a part of it was not. It goes by itself.
  void warn(String text, {ToastAction? action, String? slot}) => _put(
    slot,
    () => toasts.warning(text, duration: _time(action), action: action),
  );

  /// Something did not work. It stays until it is closed.
  void problem(String text, {ToastAction? action, String? slot}) =>
      _put(slot, () => toasts.error(text, duration: 0, action: action));

  /// [text] says what was done, [back] undoes it. With [whenGone] the message
  /// is not about the open workspace: it stays when that closes, and what
  /// cannot be undone happens once it has gone.
  String undo(
    String text,
    void Function() back, {
    String? slot,
    void Function()? whenGone,
  }) {
    late final String shown;
    shown = done(
      text,
      slot: slot,
      action: ToastAction(
        label: huiText('Undo'),
        onPressed: () {
          _whenGone.remove(shown);
          back();
        },
      ),
    );
    if (whenGone == null) {
      _undoable.add(shown);
    } else {
      _whenGone[shown] = whenGone;
    }
    return shown;
  }

  /// Like [undo], for what can only be taken back while [holds]. The message
  /// goes with the change of [on] that ends it.
  void undoWhile(
    String text,
    void Function() back, {
    required Listenable on,
    required bool Function() holds,
    String? slot,
  }) {
    final String shown = undo(text, back, slot: slot);
    void follow() {
      if (_undoable.contains(shown) && holds()) return;
      on.removeListener(follow);
      _undoable.remove(shown);
      toasts.dismiss(shown);
    }

    on.addListener(follow);
  }

  /// [text] says what the last step in [store] did. After another step, or in
  /// another document, Undo would take back something else.
  void undoStep(String text, EditorStore store, {String? slot}) {
    final UndoEntry? step = store.lastStep;
    if (step == null) {
      done(text, slot: slot);
      return;
    }
    undoWhile(
      text,
      store.performUndo,
      on: store,
      holds: () => identical(store.lastStep, step),
      slot: slot,
    );
  }

  /// Takes away every message with Undo about the workspace that closes.
  void dropUndo() {
    _undoable
      ..forEach(toasts.dismiss)
      ..clear();
  }

  void clear(String slot) {
    final String? shown = _slots.remove(slot);
    if (shown != null) toasts.dismiss(shown);
  }

  static int _time(ToastAction? action) => action == null ? 4000 : 8000;

  String _put(String? slot, String Function() show) {
    if (slot == null) return show();
    clear(slot);
    return _slots[slot] = show();
  }
}
