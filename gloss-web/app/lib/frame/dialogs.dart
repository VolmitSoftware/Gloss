import 'package:arcane_ui/arcane_ui.dart';

import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/watch.dart';
import '../state/notifier.dart';

/// Tells what is inside a dialog how to close it.
class DialogScope extends InheritedWidget {
  const DialogScope({required this.close, required super.child, super.key});

  final void Function() close;

  static DialogScope of(BuildContext context) {
    final DialogScope? scope = context
        .dependOnInheritedWidgetOfExactType<DialogScope>();
    assert(scope != null, 'No DialogScope above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(DialogScope oldWidget) => false;
}

/// The open dialogs, the newest on top. `session.dialogs` opens them.
class DialogLayer extends StatelessWidget {
  const DialogLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final EditorUi ui = session.ui;
    return Watch<int>(
      on: <Listenable>[ui],
      pick: () => Object.hashAll(ui.dialogs),
      builder: (BuildContext context, int _) => Collection(
        gap: 0,
        children: <Widget>[
          for (final EditorDialog dialog in ui.dialogs)
            _OpenDialog(dialog, key: ValueKey<EditorDialog>(dialog)),
        ],
      ),
    );
  }
}

class _OpenDialog extends StatelessWidget {
  const _OpenDialog(this.dialog, {super.key});

  final EditorDialog dialog;

  @override
  Widget build(BuildContext context) {
    final EditorUi ui = EditorScope.of(context).ui;
    void close() => ui.close(dialog.id);
    return DialogScope(close: close, child: dialog.build(close));
  }
}
