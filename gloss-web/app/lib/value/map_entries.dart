import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../property/document_editor.dart' show PlacedIssue;
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/edit_field.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'inner_rows.dart';
import 'kept_values.dart';
import 'map_order.dart';
import 'map_rows.dart';
import 'name_field.dart';
import 'name_source.dart';

/// The entries of a [MapRows]: a name and a value on each line, a search once
/// there are many, and a field for one more name.
class MapEntries extends StatefulWidget {
  const MapEntries(this.spec, this.part, {super.key});

  final MapRows spec;
  final PropertyContext part;

  /// From this many entries on they can be searched.
  static const int searchFrom = 13;

  /// How many show at first, and with every press on "more".
  static const int step = 60;

  @override
  State<MapEntries> createState() => _MapEntriesState();
}

class _MapEntriesState extends State<MapEntries> {
  String _query = '';
  int _shown = MapEntries.step;
  int _lit = 0;

  /// The entry whose name is being written.
  String? _renames;

  /// The open one of the entries that can be moved.
  String? _open;

  MapRows get _spec => widget.spec;
  PropertyContext get _part => widget.part;
  JsonPath get _place => _part.root.join(_spec.path);

  Map<String, Object?> get _map => switch (_part.value(_spec.path)) {
    final Map<String, Object?> map => map,
    _ => const <String, Object?>{},
  };

  /// What a name has against it, or null when the map may have it.
  String? _check(String name) {
    if (name.isEmpty) return huiText('Give the key a name.');
    if (_map.containsKey(name)) {
      return huiText('{key} is already here.', <String, Object?>{'key': name});
    }
    return _spec.names.check(name);
  }

  void _focusValue(String name) {
    if (_spec.ordered && _open != name) setState(() => _open = name);
    _part.session.focus(rowId(_part, _spec.value(_spec.path.key(name)).path));
  }

  String? _add(String typed) {
    final String name = _spec.names.write(typed);
    if (_check(name) case final String reason) return reason;
    final String? refused = _part.document.write(
      _place.key(name),
      _spec.start(_part, name),
      step: 'add $name',
    );
    if (refused != null) return refused;
    setState(() {
      _query = '';
      // It stands at the end of the file, so it has to be among those shown.
      if (_map.length > _shown) _shown = _map.length;
    });
    _focusValue(name);
    return null;
  }

  String? _rename(String from, String typed) {
    final String name = _spec.names.write(typed);
    if (name != from) {
      if (_check(name) case final String reason) return reason;
      final String? refused = _part.document.rename(
        _place,
        from,
        name,
        step: 'rename $from',
      );
      if (refused != null) return refused;
      KeptValues.moved(_part, _place.key(from));
    }
    if (!_spec.ordered) _stopRenaming(name);
    return null;
  }

  void _renameInOrder(String from, String typed) {
    final String name = _spec.names.write(typed);
    if (_rename(from, typed) case final String reason) {
      return _part.session.messages.problem(reason, slot: 'entry');
    }
    if (_open == from) setState(() => _open = name);
    _part.session.focus(MapOrder.rowIdOf(_place.key(name)));
  }

  void _move(int from, int to) {
    final String? refused = _part.document.move(
      _place,
      from,
      to,
      step: 'move ${_map.keys.elementAt(from)}',
    );
    if (refused != null) _part.session.messages.problem(refused, slot: 'entry');
  }

  void _stopRenaming(String name) {
    if (!mounted) return;
    setState(() => _renames = null);
    _focusValue(name);
  }

  void _startRenaming(String name) {
    setState(() => _renames = name);
    _part.session.focus('name-${_place.key(name).text}');
  }

  void _remove(String name) {
    final List<String> names = _map.keys.toList();
    final int at = names.indexOf(name);
    final String? refused = _part.document.remove(
      _place.key(name),
      step: 'delete $name',
    );
    if (refused != null) {
      return _part.session.messages.problem(refused, slot: 'entry');
    }
    _part.session.messages.undoStep(
      huiText('Deleted {name}', <String, Object?>{'name': name}),
      _part.workspace.store,
      slot: 'entry',
    );
    names.removeAt(at);
    if (names.isEmpty) return;
    final String next = names[at.clamp(0, names.length - 1)];
    if (_spec.ordered) {
      _part.session.focus(MapOrder.rowIdOf(_place.key(next)));
    } else {
      _focusValue(next);
    }
  }

  bool _matches(MapEntry<String, Object?> entry) {
    final String needle = _query.trim().toLowerCase();
    return needle.isEmpty ||
        entry.key.toLowerCase().contains(needle) ||
        switch (entry.value) {
          final String text => text.toLowerCase().contains(needle),
          final Object? value => jsonEncode(
            value,
          ).toLowerCase().contains(needle),
        };
  }

  /// Brings an entry into the list that a problem or a search leads to.
  void _follow(LitPath? lit) {
    if (lit?.path == null || lit!.number == _lit) return;
    _lit = lit.number;
    final JsonPath? below = lit.path!.from(_place);
    if (below == null || below.isDocument) return;
    final int at = _map.keys.toList().indexOf('${below.steps.first}');
    if (at < 0) return;
    _query = '';
    if (at >= _shown) _shown = at + 1;
    if (_spec.ordered) _open = '${below.steps.first}';
  }

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
    rowGap: Length.px(4),
  );
  static const BoxStyle _inset = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    align: BoxAlign.stretch,
    padding: Insets.symmetric(horizontal: Length.px(8), vertical: Length.px(4)),
  );

  @override
  Widget build(BuildContext context) {
    final Object? raw = _part.value(_spec.path);
    if (raw != null && raw is! Map<String, Object?>) return Unreadable(_part);
    _follow(LitPath.of(context));
    final Map<String, Object?> map = _map;
    if (_renames != null && !map.containsKey(_renames)) _renames = null;
    final List<MapEntry<String, Object?>> found = <MapEntry<String, Object?>>[
      ...map.entries.where(_matches),
    ];
    final int left = found.length - _shown;
    final RowProblems? problems = RowProblems.of(context);
    final String label = _spec.label == null ? '' : labelOf(_part, _spec);
    return StyledBox(
      styles: const <BoxStyle>[_column],
      children: <Widget>[
        if (map.length >= MapEntries.searchFrom || _query.isNotEmpty)
          StyledBox(
            styles: const <BoxStyle>[_inset],
            children: <Widget>[
              WorkSearch(
                label: huiText('Search'),
                clearLabel: huiText('Clear search'),
                value: _query,
                matches: found.length,
                onChanged: (String query) => setState(() {
                  _query = query;
                  _shown = MapEntries.step;
                }),
              ),
            ],
          ),
        if (found.isNotEmpty && _spec.ordered)
          MapOrder(
            _spec,
            _part,
            entries: found.take(_shown).toList(),
            length: map.length,
            open: _open,
            onOpen: (String? name) =>
                name == null ? setState(() => _open = null) : _focusValue(name),
            onMove: _move,
            onRename: _renameInOrder,
            onRemove: _remove,
          )
        else if (found.isNotEmpty)
          WorkProperties(
            children: <Widget>[
              for (final MapEntry<String, Object?> entry in found.take(_shown))
                _entry(entry, problems, LitPath.of(context)),
            ],
          )
        else
          StyledBox(
            styles: <BoxStyle>[
              _inset,
              BoxStyle(color: WorkColors.of(context).muted),
            ],
            children: <Widget>[
              StyledBox.text(
                _query.trim().isNotEmpty
                    ? huiText('Nothing matches')
                    : (_spec.empty ?? const Words('Nothing here yet')).text,
              ),
            ],
          ),
        if (left > 0)
          StyledBox(
            styles: const <BoxStyle>[_inset],
            children: <Widget>[
              Button.ghost(
                label: huiText('{count} more', <String, Object?>{
                  'count': left,
                }),
                size: ButtonSize.sm,
                onPressed: () => setState(() => _shown += MapEntries.step),
              ),
            ],
          ),
        if (!_part.locked && map.length < (_spec.limit ?? map.length + 1))
          _NewName(_part, _spec, label, _add),
      ],
    );
  }

  Widget _entry(
    MapEntry<String, Object?> entry,
    RowProblems? problems,
    LitPath? lit,
  ) {
    final String name = entry.key;
    final JsonPath place = _place.key(name);
    final bool renames = _renames == name;
    final bool asked = lit?.path != null && place.contains(lit!.path!);
    return WorkMemo(
      key: ValueKey<String>('entry-${place.text}'),
      inputs: (
        jsonEncode(entry.value),
        renames,
        _part.locked,
        _part.advanced,
        asked ? lit.number : 0,
        <String>[
          for (final PlacedIssue issue
              in problems?.issues ?? const <PlacedIssue>[])
            if (place.contains(issue.path)) issue.issue.message,
        ].join('\n'),
      ),
      builder: () {
        if (renames) return _renameRow(name);
        final RowSpec row = _spec.value(_spec.path.key(name));
        return RowTools(
          row: row,
          tools: _part.locked ? const <Widget>[] : _tools(name),
          child: row.build(_part),
        );
      },
    );
  }

  List<Widget> _tools(String name) => <Widget>[
    IconButton(
      icon: ArcaneIcon.pencil(size: IconSize.sm),
      size: ButtonSize.iconSm,
      tooltip: huiText('Rename'),
      semanticLabel: huiText('Rename {name}', <String, Object?>{'name': name}),
      onPressed: () => _startRenaming(name),
    ),
    IconButton(
      icon: ArcaneIcon.x(size: IconSize.sm),
      size: ButtonSize.iconSm,
      tooltip: huiText('Delete'),
      semanticLabel: huiText('Delete {name}', <String, Object?>{'name': name}),
      onPressed: () => _remove(name),
    ),
  ];

  Widget _renameRow(String name) => _RenameRow(
    id: 'name-${_place.key(name).text}',
    name: name,
    source: _sourceOf(_part, _spec.names),
    onName: (String next) => _rename(name, next),
    onDone: () => _stopRenaming(name),
  );
}

NameSource? _sourceOf(PropertyContext part, MapNames names) =>
    names.catalog == null
    ? null
    : NameSource(
        part.session,
        part.workspace,
        names.catalog!,
        form: names.formIn(part.workspace.store.docType.kind),
      );

/// The name of an entry as a field. Enter and leaving it take the name, Escape
/// puts the old one back.
class _RenameRow extends StatefulWidget {
  const _RenameRow({
    required this.id,
    required this.name,
    required this.source,
    required this.onName,
    required this.onDone,
  });

  final String id, name;
  final NameSource? source;
  final String? Function(String name) onName;
  final VoidCallback onDone;

  @override
  State<_RenameRow> createState() => _RenameRowState();
}

class _RenameRowState extends State<_RenameRow> {
  String? _refused;
  bool _isDone = false;

  void _refuse(String? reason) {
    if (mounted && reason != _refused) setState(() => _refused = reason);
  }

  String? _take(String name) {
    if (_isDone) return null;
    final String? reason = widget.onName(name);
    _isDone = reason == null;
    return reason;
  }

  bool _key(KeyPress press) {
    final bool ends =
        press.key == BoxKey.escape || press.key == BoxKey.enter && !_isDone;
    if (!ends) return false;
    // The field takes a changed name first.
    if (press.key == BoxKey.enter) {
      PageWindow.of(context).afterBuild(() {
        if (mounted && !_isDone && _refused == null) widget.onDone();
      });
      return false;
    }
    _isDone = true;
    widget.onDone();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final String label = huiText('Name');
    return WorkProperty(
      label: label,
      controlId: widget.id,
      problem: _refused,
      control: switch (widget.source) {
        final NameSource source => NameField(
          source: source,
          id: widget.id,
          label: label,
          value: widget.name,
          free: true,
          onRefused: _refuse,
          onName: _take,
        ),
        null => EditField(
          id: widget.id,
          label: label,
          value: widget.name,
          code: true,
          whenLeft: true,
          onKey: _key,
          onRefused: _refuse,
          onText: _take,
        ),
      },
      tools: <Widget>[
        IconButton(
          icon: ArcaneIcon.check(size: IconSize.sm),
          size: ButtonSize.iconSm,
          tooltip: huiText('Done'),
          onPressed: () {
            if (!_isDone && _refused == null) widget.onDone();
          },
        ),
      ],
    );
  }
}

/// The field for one more name.
class _NewName extends StatefulWidget {
  const _NewName(this.part, this.spec, this.label, this.onAdd);

  final PropertyContext part;
  final MapRows spec;
  final String label;
  final String? Function(String name) onAdd;

  @override
  State<_NewName> createState() => _NewNameState();
}

class _NewNameState extends State<_NewName> {
  String _draft = '';
  String? _refused;

  void _refuse(String? reason) {
    if (mounted && reason != _refused) setState(() => _refused = reason);
  }

  void _add() {
    final String? reason = widget.onAdd(_draft);
    setState(() {
      _refused = reason;
      if (reason == null) _draft = '';
    });
  }

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(4),
    grow: 1,
    minWidth: Length.zero,
  );
  static const BoxStyle _name = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final String id = 'new-${widget.part.root.join(widget.spec.path).text}';
    final String label = huiText('Add');
    final NameSource? source = _sourceOf(widget.part, widget.spec.names);
    return WorkProperty(
      label: label,
      controlId: id,
      problem: _refused,
      control: source != null
          ? NameField(
              source: source,
              id: id,
              label: label,
              value: '',
              placeholder: huiText('Name'),
              free: true,
              adds: true,
              onRefused: _refuse,
              onName: widget.onAdd,
            )
          : StyledBox(
              styles: const <BoxStyle>[_line],
              children: <Widget>[
                StyledBox(
                  styles: const <BoxStyle>[_name],
                  children: <Widget>[
                    WorkText(
                      id: id,
                      label: label,
                      value: _draft,
                      placeholder: huiText('Name'),
                      code: true,
                      onChanged: (String text) => setState(() {
                        _draft = text;
                        _refused = null;
                      }),
                      onSubmitted: (_) => _add(),
                    ),
                  ],
                ),
                AddName(onPressed: _draft.trim().isEmpty ? null : _add),
              ],
            ),
    );
  }
}
