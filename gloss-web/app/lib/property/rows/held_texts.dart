import 'package:arcane_ui/arcane_ui.dart';

/// The fields of a page with a text that the document does not have: it was
/// refused, or it counts only when the field is left. The keys for Undo belong
/// to such a text. Everywhere else on the page they do what the buttons do.
class HeldTexts extends InheritedWidget {
  const HeldTexts(this._ids, {required super.child, super.key});

  final Set<String> _ids;

  /// Notes whether the field or the row [id] holds one.
  static void note(BuildContext context, String? id, {required bool held}) {
    final HeldTexts? page = context
        .dependOnInheritedWidgetOfExactType<HeldTexts>();
    if (page == null || id == null) return;
    held ? page._ids.add(id) : page._ids.remove(id);
  }

  @override
  bool updateShouldNotify(HeldTexts oldWidget) => false;
}
