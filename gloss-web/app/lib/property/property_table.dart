import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/finding.dart';
import '../commands/key_handler.dart';
import '../commands/key_table.dart';
import '../frame/kit_words.dart';
import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../library/row_parts.dart';
import '../logic/validation.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../state/editor_store.dart' show EditorView;
import 'json_path.dart';
import 'page_rows.dart';
import 'part_tree.dart';
import 'property_context.dart';
import 'rows/held_texts.dart';
import 'rows/property_row.dart';
import 'specs.dart';

/// The filter, the groups and the rows of one part.
class PropertyTable extends StatefulWidget {
  const PropertyTable({
    required this.part,
    required this.parts,
    required this.around,
    this.maxWidth,
    super.key,
  });

  final OpenPart part;
  final PartTree parts;

  /// What every row is drawn from beside its value.
  final Object around;
  final double? maxWidth;

  /// From this many settings on they can be searched.
  static const int searchFrom = 13;

  @override
  State<PropertyTable> createState() => _PropertyTableState();
}

class _PropertyTableState extends State<PropertyTable> {
  String _query = '';
  bool _onlySet = false;
  int _shown = 0;

  /// Groups that opened by themselves, for a problem or for a setting that
  /// somebody asked for. They stay open until the person folds them.
  final Set<String> _opened = <String>{};

  /// The fields that hold a text of their own.
  final Set<String> _held = <String>{};

  /// A field writes as somebody types, so its keys take the steps of the
  /// document back, and not the letters.
  bool _undo(KeyPress press) {
    if (!press.typing) return false;
    final String? command = KeyTable.stepOf(press);
    if (command == null) return false;
    if (_held.any(PageWindow.of(context).holdsFocus)) return false;
    _session.commands.run(command);
    return true;
  }

  EditorSession get _session => widget.part.context.session;
  EditorUi get _ui => _session.ui;

  String _key(GroupSpec group) =>
      '${widget.part.context.kind.name}/${widget.part.ref.group}/${group.id}';

  bool _isOpen(PageGroup group) {
    if (_query.trim().isNotEmpty) return true;
    final String key = _key(group.spec);
    if (_opened.contains(key)) return true;
    return _ui.groupOpen(key) ?? group.spec.open;
  }

  void _toggle(PageGroup group, bool open) {
    _opened.remove(_key(group.spec));
    _ui.setGroup(_key(group.spec), open);
    if (mounted) setState(() {});
  }

  /// Brings the setting that was asked for into view.
  void _follow(Reveal? reveal) {
    if (reveal == null || reveal.number == _shown) return;
    _shown = reveal.number;
    if (!widget.part.context.root.contains(reveal.path)) return;
    _query = '';
    _onlySet = false;
    final GroupSpec? group = reveal.path == widget.part.context.root
        ? PageRows.nameOf(widget.part)?.group
        : PageRows.groupOf(widget.part, reveal.path);
    if (group != null) _opened.add(_key(group));
  }

  @override
  Widget build(BuildContext context) {
    final Reveal? reveal = _ui.reveal;
    _follow(reveal);
    final PageRows page = PageRows.read(
      widget.part,
      widget.parts,
      query: _query,
      onlySet: _onlySet,
    );
    for (final PageGroup group in page.groups) {
      final String key = _key(group.spec);
      if (group.hasProblem && _ui.groupOpen(key) == null) _opened.add(key);
    }
    final bool filtered = _query.trim().isNotEmpty || _onlySet;
    final Widget list = LitPath(
      path: reveal?.path,
      number: reveal?.number ?? 0,
      child: StyledBox(
        onKey: _undo,
        styles: const <BoxStyle>[
          BoxStyle(
            display: BoxDisplay.flex,
            direction: FlexDirection.column,
            minWidth: Length.zero,
            rowGap: Length.px(4),
          ),
        ],
        children: <Widget>[
          for (final HuiIssue issue in page.loose) _LooseProblem(issue),
          for (final PageGroup group in page.groups)
            _Group(
              group: group,
              open: _isOpen(group),
              around: widget.around,
              reveal: reveal,
              onToggle: (bool open) => _toggle(group, open),
              key: ValueKey<String>('group-${group.spec.id}'),
            ),
          if (page.groups.isEmpty)
            WorkEmpty(
              title: filtered
                  ? huiText('Nothing matches')
                  : huiText('Nothing to set'),
              icon: filtered ? ArcaneIcon.search : ArcaneIcon.slidersHorizontal,
              actions: <Widget>[
                if (filtered)
                  Button.outline(
                    label: _query.trim().isEmpty
                        ? huiText('Show all')
                        : huiText('Clear search'),
                    size: ButtonSize.sm,
                    onPressed: () => setState(() {
                      _query = '';
                      _onlySet = false;
                    }),
                  ),
              ],
            ),
          if (page.inAdvanced > 0)
            StyledBox(
              styles: const <BoxStyle>[
                BoxStyle(padding: Insets.all(Length.px(6))),
              ],
              children: <Widget>[
                WorkList(
                  label: huiText('Advanced'),
                  onKey: (KeyPress press, String _) =>
                      KeyCommands(_session).letter(press),
                  children: <Widget>[
                    advancedRow(
                      _session,
                      id: 'settings-advanced',
                      text: huiPlural(
                        'properties.in_advanced',
                        page.inAdvanced,
                        oneEnglish: '{count} setting in Advanced',
                        otherEnglish: '{count} settings in Advanced',
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          grow: 1,
          minWidth: Length.zero,
          minHeight: Length.zero,
        ),
      ],
      children: <Widget>[
        if (filtered || page.all >= PropertyTable.searchFrom)
          _Filter(
            query: _query,
            onlySet: _onlySet,
            page: page,
            maxWidth: widget.maxWidth,
            onQuery: (String query) => setState(() => _query = query),
            onOnlySet: (bool set) => setState(() => _onlySet = set),
          ),
        WorkScroll(
          id: Places.settings,
          maxWidth: widget.maxWidth,
          child: HeldTexts(_ui.heldTexts = _held, child: list),
        ),
      ],
    );
  }
}

/// Search, and all settings or only the ones the file has.
class _Filter extends StatelessWidget {
  const _Filter({
    required this.query,
    required this.onlySet,
    required this.page,
    required this.onQuery,
    required this.onOnlySet,
    this.maxWidth,
  });

  final String query;
  final bool onlySet;
  final PageRows page;
  final ValueChanged<String> onQuery;
  final ValueChanged<bool> onOnlySet;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      const BoxStyle(
        display: BoxDisplay.flex,
        align: BoxAlign.center,
        wrap: true,
        columnGap: Length.px(8),
        rowGap: Length.px(6),
        shrink: 0,
        width: Length.full,
        padding: Insets.symmetric(
          horizontal: Length.px(8),
          vertical: Length.px(6),
        ),
      ),
      if (maxWidth case final double width)
        BoxStyle(maxWidth: Length.px(width), alignSelf: BoxAlign.center),
    ],
    children: <Widget>[
      StyledBox(
        semantics: BoxSemantics(
          role: BoxRole.search,
          label: huiText('Search settings'),
        ),
        styles: const <BoxStyle>[
          BoxStyle(
            display: BoxDisplay.flex,
            direction: FlexDirection.column,
            grow: 1,
            basis: Length.px(140),
            minWidth: Length.zero,
          ),
        ],
        children: <Widget>[
          // The whole name does not fit beside the choice in most languages.
          WorkSearch(
            id: Places.settingsSearch,
            label: huiText('Search'),
            clearLabel: huiText('Clear search'),
            value: query,
            onChanged: onQuery,
          ),
        ],
      ),
      WorkChoice<bool>(
        label: huiText('Settings'),
        value: onlySet,
        onChanged: onOnlySet,
        options: <WorkOption<bool>>[
          WorkOption<bool>(
            false,
            huiText('All {count}', <String, Object?>{'count': page.all}),
          ),
          WorkOption<bool>(
            true,
            huiText('Set {count}', <String, Object?>{'count': page.set}),
          ),
        ],
      ),
    ],
  );
}

class _LooseProblem extends StatelessWidget {
  const _LooseProblem(this.issue);

  final HuiIssue issue;

  @override
  Widget build(BuildContext context) => WorkNotices(<WorkNotice>[
    WorkNotice(
      id: 'loose-${issue.path}',
      tone: issue.severity.tone,
      text: issue.message,
    ),
  ]);
}

class _Group extends StatelessWidget {
  const _Group({
    required this.group,
    required this.open,
    required this.around,
    required this.reveal,
    required this.onToggle,
    super.key,
  });

  final PageGroup group;
  final bool open;
  final Object around;
  final Reveal? reveal;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final GroupSpec spec = group.spec;
    final PartContext part = group.context;
    final JsonPath? counted = spec.count;
    final Object? list = counted == null ? null : part.value(counted);
    final int entries = switch (list) {
      final List<Object?> list => list.length,
      final Map<String, Object?> map => map.length,
      _ => 0,
    };
    return WorkGroup(
      label: spec.label.text,
      open: open,
      onToggle: onToggle,
      // How many entries there are stands behind the name, and how many
      // settings the file has at the end.
      summary: entries == 0 ? null : '$entries',
      count: list != null && group.rows.length == 1 ? 0 : group.set,
      countLabel: (int set) =>
          huiText('{count} set', <String, Object?>{'count': set}),
      tools: <Widget>[
        if (!part.locked && !group.cannotBeRead)
          for (final GroupAction action in spec.actions) _action(action, part),
      ],
      builder: () => group.cannotBeRead ? _broken(part.session) : _rows(part),
    );
  }

  static Widget _action(GroupAction action, PartContext part) {
    final String? off = action.offWhen?.call(part);
    return IconButton(
      icon: action.icon(size: IconSize.sm),
      size: ButtonSize.iconSm,
      tooltip: off ?? action.label.text,
      semanticLabel: action.label.text,
      disabled: off != null,
      onPressed: () => action.run(part),
    );
  }

  static Widget _broken(EditorSession session) => WorkEmpty(
    title: huiText('Cannot be read'),
    icon: ArcaneIcon.fileX,
    actions: <Widget>[
      Button.outline(
        label: huiText('Open Code'),
        size: ButtonSize.sm,
        onPressed: () => session.showView(EditorView.code),
      ),
    ],
  );

  Widget _rows(PartContext part) => WorkProperties(
    children: <Widget>[
      if (group.spec.follows != null) _Follows(group: group),
      if (!group.follows)
        for (final PageRow row in group.rows)
          WorkMemo(
            // Facts have no place of their own, so their name counts as well.
            key: ValueKey<String>(
              '${row.spec.path.text}/${row.spec.label?.english}',
            ),
            inputs: (
              around,
              part.root,
              _Same(row.spec.watch(part)),
              row.spec.paths.map(part.isWritten).join(),
              _Same(<Object?>[
                for (final issue in row.issues)
                  '${issue.issue.severity.name} ${issue.issue.message}',
              ]),
              _asked(row.spec, part) ? reveal!.number : 0,
              group.rows.length == 1,
            ),
            builder: () => RowProblems(
              row: row.spec,
              issues: row.issues,
              alone: group.rows.length == 1,
              child: row.spec.build(part),
            ),
          ),
    ],
  );

  bool _asked(RowSpec row, PartContext part) {
    final JsonPath? path = reveal?.path;
    return path != null &&
        row.paths.any((JsonPath own) => part.root.join(own).contains(path));
  }
}

/// Lets a group of a look take its values from Default, or have its own.
class _Follows extends StatelessWidget {
  const _Follows({required this.group});

  final PageGroup group;

  @override
  Widget build(BuildContext context) {
    final PartContext part = group.context;
    final GroupSpec spec = group.spec;
    final String id = 'follows-${part.root.text}-${spec.id}';
    return WorkProperty(
      label: spec.same.text,
      controlId: id,
      control: ToggleSwitch(
        states: KitWords.onOff,
        id: id,
        value: group.follows,
        label: '',
        // Every group of a look has one of these.
        ariaLabel: '${spec.same.text}, ${spec.label.text}',
        onChanged: part.locked
            ? null
            : (bool follows) {
                final String? problem = follows ? _follow(part) : _own(part);
                if (problem != null) part.session.messages.problem(problem);
              },
      ),
    );
  }

  Iterable<JsonPath> get _paths =>
      group.spec.rows.expand((RowSpec row) => row.paths);

  /// Starts with what Default has.
  String? _own(PartContext part) {
    final Map<JsonPath, Object?> values = <JsonPath, Object?>{};
    for (final RowSpec row in group.spec.rows) {
      for (final JsonPath path in row.paths) {
        final Object? value =
            part.document.read(group.spec.follows!.join(path)) ??
            (path == row.path ? row.fresh(part) : part.defaultAt(path));
        if (value != null) values[part.root.join(path)] = value;
      }
    }
    return values.isEmpty
        ? huiText('Default sets nothing here.')
        : part.document.writeAll(
            values,
            step: 'change ${group.spec.label.text}',
          );
  }

  String? _follow(PartContext part) =>
      part.document.change((Map<String, Object?> document) {
        Object? next = document;
        for (final JsonPath path in _paths) {
          final JsonPath place = part.root.join(path);
          if (place.exists(next)) next = jsonWithout(next, place);
        }
        return next;
      }, step: 'reset ${group.spec.label.text}');
}

/// Compares values of a file by what they say, because a change anywhere
/// makes all of them anew.
final class _Same {
  const _Same(this.value);

  final Object? value;

  @override
  bool operator ==(Object other) =>
      other is _Same && sameJson(value, other.value);

  @override
  int get hashCode => 0;
}
