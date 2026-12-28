import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../config/defaults.dart' show createDefaultAction;
import '../../frame/reading_order.dart';
import '../../l10n/hui_localizations.dart';
import '../../property/add_button.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../session/editor_session.dart';
import '../../state/editor_store.dart' show StoreNames;
import '../action_rows.dart';
import '../drawn_line.dart';
import '../entry_list.dart';
import '../inner_rows.dart';
import 'action_body.dart';
import 'action_kinds.dart';
import 'action_lists.dart';
import 'action_presets.dart';

/// The outermost list of a tree of actions. Lists deep inside open in its
/// place, one page after the other.
class ActionTree extends StatefulWidget {
  const ActionTree({
    required this.place,
    required this.scope,
    required this.child,
    super.key,
  });

  /// Where the outermost list stands in the document.
  final JsonPath place;
  final ActionScope scope;
  final Widget child;

  @override
  State<ActionTree> createState() => ActionTreeState();
}

class ActionTreeState extends State<ActionTree> {
  /// The list that shows in place of the outermost one.
  JsonPath? _page;
  int _lit = 0;

  /// How many lists stand inside each other before one gets a page.
  static const int deepest = 3;

  void open(JsonPath? page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) => _Around(
    tree: this,
    scope: widget.scope,
    page: _page ?? widget.place,
    child: widget.child,
  );
}

class _Around extends InheritedWidget {
  const _Around({
    required this.tree,
    required this.scope,
    required this.page,
    required super.child,
  });

  final ActionTreeState tree;
  final ActionScope scope;
  final JsonPath page;

  static _Around of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Around>()!;

  /// The lists that lead to [path].
  List<ActionList> listsTo(PropertyContext part, JsonPath path) =>
      actionListsTo(tree.widget.place, path, part.document.read);

  @override
  bool updateShouldNotify(_Around oldWidget) =>
      page != oldWidget.page || scope != oldWidget.scope;
}

/// What stands in the row of the outermost list: itself, or the page of a
/// list inside with the way back.
class ActionTreeBody extends StatelessWidget {
  const ActionTreeBody(this.spec, this.part, {super.key});

  final ActionRows spec;
  final PropertyContext part;

  @override
  Widget build(BuildContext context) {
    final _Around around = _Around.of(context);
    final ActionTreeState tree = around.tree;
    final LitPath? lit = LitPath.of(context);
    JsonPath page = around.page;
    if (lit?.path != null && lit!.number != tree._lit) {
      tree._lit = lit.number;
      final List<ActionList> lists = around.listsTo(part, lit.path!);
      final int last = lists.length - 1;
      final JsonPath wanted =
          lists[last - last % (ActionTreeState.deepest + 1)].path;
      if (wanted != page) {
        page = wanted;
        PageWindow.of(context)
            .afterBuild(() => tree.mounted ? tree.open(wanted) : null);
      }
    }
    // An undo may take the list away that has the page.
    final bool isRoot =
        page == tree.widget.place || part.document.read(page) is! List;
    if (isRoot) return _ActionEntries(part, spec.path, around);
    final List<ActionList> lists = around.listsTo(part, page);
    final int outer = lists.length - 1 - (ActionTreeState.deepest + 1);
    final JsonPath back = outer > 0 ? lists[outer].path : tree.widget.place;
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(
              display: BoxDisplay.flex,
              align: BoxAlign.center,
              minWidth: Length.zero,
              padding: Insets.symmetric(vertical: Length.px(2)),
            ),
          ],
          children: <Widget>[
            Button.ghost(
              label: _nameOf(page),
              icon: backIcon(context)(size: IconSize.sm),
              size: ButtonSize.sm,
              semanticLabel: '${huiText('Back')}: ${_nameOf(page)}',
              onPressed: () =>
                  tree.open(back == tree.widget.place ? null : back),
            ),
          ],
        ),
        _ActionEntries(
          part,
          page.from(part.root)!,
          around,
          key: ValueKey<String>('page-${page.text}'),
        ),
      ],
    );
  }

  /// `3. Repeat`, the action that a list stands in.
  String _nameOf(JsonPath page) {
    JsonPath? place = page;
    while (place != null) {
      final Object? value = part.document.read(place);
      if (place.last case final int index
          when value is Map<String, Object?> &&
              ActionKind.of(value['type']) != null) {
        return '${index + 1}. ${ActionKind.of(value['type'])!.label.text}';
      }
      place = place.parent;
    }
    return huiText('Actions');
  }
}

/// A list inside of an action, or the way to its page.
class InnerActions extends StatelessWidget {
  const InnerActions(this.spec, this.part, {super.key});

  final ActionRows spec;
  final PropertyContext part;

  @override
  Widget build(BuildContext context) {
    final _Around around = _Around.of(context);
    final JsonPath place = part.root.join(spec.path);
    final int depth =
        around.listsTo(part, place).length -
        around.listsTo(part, around.page).length;
    if (depth <= ActionTreeState.deepest) {
      return _ActionEntries(part, spec.path, around);
    }
    final Object? list = part.value(spec.path);
    final int count = list is List<Object?> ? list.length : 0;
    return StyledBox(
      styles: const <BoxStyle>[BoxStyle(display: BoxDisplay.flex)],
      children: <Widget>[
        Button.ghost(
          label: huiPlural(
            'actions.count',
            count,
            oneEnglish: '{count} action',
            otherEnglish: '{count} actions',
          ),
          icon: onwardIcon(context)(size: IconSize.sm),
          size: ButtonSize.sm,
          onPressed: () => around.tree.open(place),
        ),
      ],
    );
  }
}

class _ActionEntries extends StatelessWidget {
  const _ActionEntries(this.part, this.path, this.around, {super.key});

  final PropertyContext part;
  final JsonPath path;
  final _Around around;

  @override
  Widget build(BuildContext context) {
    final Object? value = part.value(path);
    if (value != null &&
        (value is! List<Object?> ||
            value.any((Object? entry) => entry is! Map<String, Object?>))) {
      return Unreadable(part);
    }
    final JsonPath place = part.root.join(path);
    final ActionList list = around.listsTo(part, place).last;
    final bool fires = around.scope.clicks && list.fires;
    return EntryList(
      part: part,
      path: path,
      label: huiText('Actions'),
      entry: 'action',
      empty: huiText('Nothing here yet'),
      limit: place == around.tree.widget.place ? around.scope.limit : null,
      look: _look,
      body: (PropertyContext action, int index, EntryTools tools) => ActionBody(
        action,
        clicks: fires,
        calls: around.scope.calls,
        inputs: list.inputs,
        isLast: index == tools.length - 1,
        // The page of a deep list starts at the first tone again.
        depth:
            around.listsTo(part, place).length -
            around.listsTo(part, around.page).length +
            1,
      ),
      add: (void Function(Object? value) add) => _AddAction(
        part.session,
        part,
        fires: fires,
        calls: around.scope.calls,
        add: add,
      ),
    );
  }

  static EntryLook _look(PropertyContext action, int index) {
    final Map<String, Object?> value =
        action.value(JsonPath.document)! as Map<String, Object?>;
    final Object? type = value['type'];
    final ActionKind? kind = ActionKind.of(type);
    final Object? list = action.document.read(action.root.parent!);
    final String summary = ActionKind.summaryOf(value);
    return EntryLook(
      kind?.label.text ?? (type == null ? huiText('Action') : '$type'),
      summary: type == 'message' || type == 'dialog'
          ? plainText(action, summary)
          : summary,
      marks: <Widget>[
        if (value['when'] != null && type != 'if')
          WorkMark(
            huiText('Condition'),
            tone: WorkTone.neutral,
            icon: ArcaneIcon.eye,
          ),
        if (type == 'navigate' &&
            list is List<Object?> &&
            index < list.length - 1)
          WorkMark(
            navigationIsLast,
            tone: WorkTone.warning,
            icon: ArcaneIcon.triangleAlert,
          ),
      ],
    );
  }
}

/// The menu of everything that can be added to a list.
class _AddAction extends StatelessWidget {
  const _AddAction(
    this.session,
    this.part, {
    required this.fires,
    required this.calls,
    required this.add,
  });

  final EditorSession session;
  final PropertyContext part;
  final bool fires, calls;
  final void Function(Object? value) add;

  MenuItemAction _item(ActionKind kind) => MenuItemAction(
    label: kind.label.text,
    icon: kind.icon?.call(size: IconSize.sm),
    shortcut: kind.flow ? kind.type : null,
    onSelect: () => add(createDefaultAction(kind.type).toJson()),
  );

  @override
  Widget build(BuildContext context) => ArcaneDropdownMenu(
    menuLabel: huiText('Add action'),
    trigger: AddButton(huiText('Add action'), null),
    items: <ArcaneMenuItem>[
      for (final ActionKind kind in ActionKind.plain)
        if (calls || kind.type != 'call') _item(kind),
      if (fires || part.advanced) const MenuItemSeparator(),
      if (fires)
        MenuItemSubmenu(
          label: huiText('Presets'),
          backLabel: huiText('Back'),
          children: <ArcaneMenuItem>[
            for (final ActionPreset preset in _presets())
              MenuItemAction(
                label: preset.label,
                icon: preset.icon,
                onSelect: () => add(preset.build().toJson()),
              ),
          ],
        ),
      if (part.advanced)
        MenuItemSubmenu(
          label: huiText('Flow'),
          backLabel: huiText('Back'),
          children: <ArcaneMenuItem>[
            for (final ActionKind kind in ActionKind.flows) _item(kind),
          ],
        ),
    ],
  );

  List<ActionPreset> _presets() => actionPresets(
    menuId: part.workspace.store.menuId,
    recentMenus: recentMenuIds(
      part.workspace.workspace.docs,
      exclude: part.workspace.store.menuId,
    ),
  );
}
