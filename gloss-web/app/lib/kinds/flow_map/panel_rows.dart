import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/edit_field.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import 'panel_document.dart';

/// A row of the world panel. It writes through the guard of [PanelContext].
final class PanelRow extends RowSpec {
  const PanelRow(this.row) : super(JsonPath.document, null);

  final RowSpec row;

  @override
  JsonPath get path => row.path;
  @override
  Words? get label => row.label;
  @override
  String? get help => row.help;
  @override
  bool get advanced => row.advanced;
  @override
  bool Function(PropertyContext context)? get shownWhen => row.shownWhen;
  @override
  List<JsonPath> get paths => row.paths;

  /// Whether a value is allowed depends on the others.
  @override
  Object? watch(PropertyContext context) => context.value(JsonPath.document);

  @override
  Widget build(PropertyContext context) => row.build(PanelContext(context));
}

/// Numbers that stand beside each other in the transform.
class AxesRow extends RowSpec {
  const AxesRow(
    Words label,
    this.keys, {
    super.help,
    this.rule = const NumberRule(step: 0.1),
  }) : super(_transform, label);

  static const JsonPath _transform = JsonPath('transform');

  final List<String> keys;
  final NumberRule rule;

  /// The first one names the row, so that two rows of the transform differ.
  @override
  JsonPath get path => _transform.key(keys.first);
  @override
  List<JsonPath> get paths => <JsonPath>[
    for (final String key in keys) _transform.key(key),
  ];

  bool get _hasWords => keys.first.length > 1;

  static String _name(String key) => switch (key) {
    'yaw' => huiText('Yaw'),
    'pitch' => huiTextKey('field.pitch.orientation', 'Pitch'),
    'roll' => huiText('Roll'),
    _ => key.toUpperCase(),
  };

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => NumberFields(
      label: edit.label,
      least: _hasWords ? NumberFields.besideWord : 56,
      children: <Widget>[
        for (final (int index, String key) in keys.indexed)
          NumberField(
            id: index == 0 ? edit.id : null,
            label: '${edit.label} ${_name(key)}',
            letter: _name(key),
            value: context.number(_transform.key(key)),
            rule: rule,
            locked: edit.locked,
            onRefused: edit.refuse,
            onWrite: (double? next) =>
                edit.write(rule.stored(next ?? 0), at: _transform.key(key)),
          ),
      ],
    ),
    wide: NumberFields.wideIn(context),
  );
}

/// The place in the world, or beside the player that the panel follows.
final class PositionRow extends AxesRow {
  const PositionRow()
    : super(const Words('Position'), const <String>[
        'x',
        'y',
        'z',
      ], help: 'panel.transform.position');

  @override
  Widget build(PropertyContext context) =>
      context.text(const JsonPath('follow.mode')) == 'player'
      ? const _OffsetRow().build(context)
      : super.build(context);
}

final class _OffsetRow extends AxesRow {
  const _OffsetRow()
    : super(const Words('Offset from the player'), const <String>[
        'x',
        'y',
        'z',
      ], help: 'panel.transform.position');
}

// --- two values that are only right together ------------------------------------------

const JsonPath _mode = JsonPath('follow.mode');
const JsonPath _player = JsonPath('follow.targetPlayerUuid');
const JsonPath _rotation = JsonPath('follow.rotation');
const JsonPath _audience = JsonPath('visibility.mode');
const JsonPath _viewPermission = JsonPath('visibility.viewPermission');
const JsonPath _interactPermission = JsonPath('visibility.interactPermission');

/// Whether the panel stands still or goes with a player, and with whom. The
/// mode reaches the file together with the player.
final class FollowRow extends RowSpec {
  const FollowRow()
    : super(_mode, const Words('Follow mode'), help: 'panel.follow.mode');

  @override
  List<JsonPath> get paths => const <JsonPath>[_mode, _player, _rotation];

  @override
  Widget build(PropertyContext context) => _Pair(
    context: context,
    choice: this,
    options: const <(String, Words)>[
      ('none', Words('Fixed in world')),
      ('player', Words('Follow a player')),
    ],
    needs: 'player',
    second: const TextRow(
      _player,
      Words('Player UUID'),
      help: 'panel.follow.targetPlayerUuid',
    ),
    placeholder: '00000000-0000-4000-8000-000000000000',
    check: playerProblem,
    values: (String mode, String? player) => <JsonPath, Object?>{
      _mode: mode,
      _player: mode == 'player' ? player : null,
      _rotation: mode == 'none'
          ? 'fixed'
          : context.text(_mode) == 'player'
          ? context.text(_rotation)
          : 'yaw',
    },
    after: const <RowSpec>[
      ChoiceRow(
        _rotation,
        Words('Rotation behavior'),
        help: 'panel.follow.rotation',
        menu: true,
        options: <Choice>[
          ('fixed', Words('Keep fixed orientation')),
          ('yaw', Words('Follow yaw')),
          ('full', Words('Follow yaw and pitch')),
        ],
      ),
    ],
  );
}

/// Who sees the panel. The permission reaches the file together with the
/// choice that needs it.
final class AudienceRow extends RowSpec {
  const AudienceRow()
    : super(_audience, const Words('Audience'), help: 'panel.visibility.mode');

  @override
  List<JsonPath> get paths => const <JsonPath>[_audience, _viewPermission];

  @override
  Widget build(PropertyContext context) => _Pair(
    context: context,
    choice: this,
    options: const <(String, Words)>[
      ('public', Words('Public')),
      ('permission', Words('Permission required')),
      ('hidden', Words('Hidden')),
    ],
    needs: 'permission',
    second: const TextRow(
      _viewPermission,
      Words('View permission'),
      help: 'panel.visibility.viewPermission',
    ),
    placeholder: huiText('myserver.gloss.panel'),
    check: (String? permission) => permissionProblem(permission, needed: true),
    values: (String audience, String? permission) => <JsonPath, Object?>{
      _audience: audience,
      _viewPermission: audience == 'permission' ? permission : null,
      if (audience == 'hidden') _interactPermission: null,
    },
  );
}

/// A choice and the field that one of its values cannot do without. Taking
/// that value shows the field empty with its reason; the document keeps what it
/// has until the field is right, and then both are one step of undo.
class _Pair extends StatefulWidget {
  const _Pair({
    required this.context,
    required this.choice,
    required this.options,
    required this.needs,
    required this.second,
    required this.placeholder,
    required this.check,
    required this.values,
    this.after = const <RowSpec>[],
  });

  final PropertyContext context;
  final RowSpec choice, second;
  final List<(String, Words)> options;

  /// The value that needs [second].
  final String needs;
  final String placeholder;
  final String? Function(String? text) check;
  final Map<JsonPath, Object?> Function(String choice, String? second) values;

  /// Shown while [needs] is in the file.
  final List<RowSpec> after;

  @override
  State<_Pair> createState() => _PairState();
}

class _PairState extends State<_Pair> {
  /// Taken here and not in the file yet.
  bool _waits = false;

  @override
  void didUpdateWidget(_Pair oldWidget) {
    if (_stored == widget.needs) _waits = false;
  }

  String get _stored => widget.context.text(widget.choice.path);

  String? _write(String choice, String? second) =>
      widget.context.document.writeAll(<JsonPath, Object?>{
        for (final MapEntry<JsonPath, Object?> entry
            in widget.values(choice, second).entries)
          widget.context.root.join(entry.key): entry.value,
      }, step: 'change ${widget.choice.label!.text}');

  void _choose(RowEdit edit, String choice) {
    if (choice == widget.needs && _stored != widget.needs) {
      setState(() => _waits = true);
      final PageWindow window = PageWindow.of(context);
      window.afterBuild(
        () => window.focus(rowId(widget.context, widget.second.path)),
      );
      return;
    }
    setState(() => _waits = false);
    if (choice != _stored) edit.refuse(_write(choice, null));
  }

  String? _type(String text) {
    final String value = text.trim();
    final String? problem = widget.check(value);
    if (problem != null) return problem;
    return _write(widget.needs, value);
  }

  @override
  Widget build(BuildContext context) {
    final String shown = _waits ? widget.needs : _stored;
    return StyledBox(
      styles: const <BoxStyle>[_column],
      children: <Widget>[
        PropertyRow(
          widget.context,
          widget.choice,
          (RowEdit edit) => WorkChoice<String>(
            id: edit.id,
            label: edit.label,
            value: shown,
            disabled: edit.locked,
            options: <WorkOption<String>>[
              for (final (String value, Words name) in widget.options)
                WorkOption<String>(value, name.text),
            ],
            onChanged: (String choice) => _choose(edit, choice),
          ),
        ),
        if (shown == widget.needs)
          WorkProperties(
            depth: 1,
            children: <Widget>[
              PropertyRow(
                widget.context,
                widget.second,
                (RowEdit edit) => _Second(
                  edit: edit,
                  value: _waits ? '' : widget.context.text(widget.second.path),
                  placeholder: widget.placeholder,
                  waits: _waits,
                  check: widget.check,
                  onText: _type,
                ),
              ),
              if (!_waits)
                for (final RowSpec row in widget.after)
                  row.build(widget.context),
            ],
          ),
      ],
    );
  }

  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
  );
}

class _Second extends StatefulWidget {
  const _Second({
    required this.edit,
    required this.value,
    required this.placeholder,
    required this.waits,
    required this.check,
    required this.onText,
  });

  final RowEdit edit;
  final String value, placeholder;
  final bool waits;
  final String? Function(String? text) check;
  final String? Function(String text) onText;

  @override
  State<_Second> createState() => _SecondState();
}

class _SecondState extends State<_Second> {
  /// The reason stands there from the start, because without the value nothing
  /// is written.
  @override
  void initState() {
    if (!widget.waits) return;
    PageWindow.of(context).afterBuild(() {
      if (mounted) widget.edit.refuse(widget.check(''));
    });
  }

  @override
  Widget build(BuildContext context) => EditField(
    id: widget.edit.id,
    label: widget.edit.label,
    value: widget.value,
    placeholder: widget.placeholder,
    code: true,
    locked: widget.edit.locked,
    onRefused: widget.edit.refuse,
    onText: widget.onText,
  );
}
