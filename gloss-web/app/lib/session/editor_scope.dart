import 'package:arcane_ui/arcane_ui.dart';

import 'editor_session.dart';

/// The session of the page, for every screen below it. Reading it does not
/// build anything again: use a `Watch` for what can change.
class EditorScope extends InheritedWidget {
  const EditorScope({required this.session, required super.child, super.key});

  final EditorSession session;

  static EditorSession of(BuildContext context) {
    final EditorScope? scope = maybeOf(context);
    assert(scope != null, 'No EditorScope above this widget');
    return scope!.session;
  }

  static EditorScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EditorScope>();

  @override
  bool updateShouldNotify(EditorScope oldWidget) =>
      !identical(oldWidget.session, session);
}
