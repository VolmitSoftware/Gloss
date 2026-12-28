import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../property/property_context.dart';
import '../property/specs.dart';
import 'actions/action_list_view.dart';
import 'inner_rows.dart';

/// Where a list of actions stands, which says what they know.
enum ActionScope {
  menu(clicks: true, calls: true, limit: null),
  inventory(clicks: true, calls: true, limit: null),
  behavior(clicks: false, calls: false, limit: null),
  hologram(clicks: true, calls: false, limit: 32),
  dialog(clicks: false, calls: false, limit: null);

  const ActionScope({
    required this.clicks,
    required this.calls,
    required this.limit,
  });

  /// Whether a click starts them, so that they can ask which one it was.
  final bool clicks;

  /// Whether the document has named actions that they can run.
  final bool calls;

  /// How many the server takes.
  final int? limit;
}

/// A list of actions. The [scope] says which types it offers.
final class ActionRows extends RowSpec {
  const ActionRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    ActionScope this.scope = ActionScope.menu,
  });

  /// A list inside an action, which knows what the outer one knows.
  const ActionRows.inside(super.path, super.label, {super.advanced})
    : scope = null;

  final ActionScope? scope;

  @override
  Widget build(PropertyContext context) => switch (scope) {
    final ActionScope scope => ActionTree(
      place: context.root.join(path),
      scope: scope,
      child: WholeRow(context, this, ActionTreeBody(this, context)),
    ),
    null => WholeRow(context, this, InnerActions(this, context)),
  };
}
