import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../logic/gloss_text.dart';
import '../property/add_button.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/edit_field.dart';
import '../property/rows/field_box.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../stage/sprite_view.dart';
import 'catalog.dart';
import 'drawn_line.dart';
import 'entry_list.dart';
import 'icon_rows.dart';
import 'inner_rows.dart';
import 'insert_button.dart';
import 'kept_values.dart';
import 'name_source.dart';
import 'pick_row.dart';
import 'shaped_context.dart';
import 'type_select.dart';

/// A list of text lines. [textKey] is the key of the text when a line is an
/// object, and [lineRows] are what such a line has beside it.
final class LinesRow extends RowSpec {
  const LinesRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.preview = true,
    this.textKey,
    this.lineRows = const <RowSpec>[],
    this.other,
    this.icons = false,
    this.limit,
    this.empty,
    this.entry = 'line',
    this.add = const Words('Add line'),
  });

  final bool preview;
  final String? textKey;
  final List<RowSpec> lineRows;

  /// How a line looks that has no text, such as one that stands for a section
  /// of a scoreboard. Null for a text.
  final EntryLook? Function(PropertyContext line)? other;

  /// Whether a line may be an icon instead of a text.
  final bool icons;

  /// Lines after this one are not drawn by the game.
  final int? limit;
  final Words? empty;

  /// What one of them is called in the steps of Undo, and on the button.
  final String entry;
  final Words add;

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: entry,
      empty: (empty ?? const Words('Nothing here yet')).text,
      look: _look,
      firstField: (PropertyContext line) =>
          _hasText(line) ? rowId(line, _textPath(line)) : null,
      body: (PropertyContext line, int index, EntryTools tools) => _LineBody(
        spec: this,
        line: textKey == null ? line : ShapedContext(line, LineShape(textKey!)),
        text: _textPath(line),
        index: index,
        tools: tools,
      ),
      add: (void Function(Object? value) add) =>
          AddButton(this.add.text, () => add('')),
    ),
  );

  /// Where the text of a line stands. Only one with [textKey] is ever read as
  /// an object.
  JsonPath _textPath(PropertyContext line) =>
      textKey == null ? JsonPath.document : JsonPath.document.key(textKey!);

  _LineKind _kindOf(PropertyContext line) =>
      icons ? _LineKind.of(line.value(JsonPath.document)) : _LineKind.text;

  bool _hasText(PropertyContext line) =>
      _kindOf(line) == _LineKind.text && other?.call(line) == null;

  static String _string(Object? value) => value is String ? value : '';

  EntryLook _look(PropertyContext line, int index) {
    if (other?.call(line) case final EntryLook look) return look;
    final Object? value = line.value(JsonPath.document);
    final Map<String, Object?> map = value is Map<String, Object?>
        ? value
        : const <String, Object?>{};
    final bool muted = limit != null && index >= limit!;
    final List<Widget> marks = <Widget>[
      if (map.containsKey('show'))
        WorkMark(
          huiText('Show condition'),
          tone: WorkTone.neutral,
          icon: ArcaneIcon.eye,
        ),
    ];
    final _LineKind kind = _kindOf(line);
    if (kind != _LineKind.text) {
      final (String name, String? picture) = kind.shown(line);
      return EntryLook(
        kind.label.text,
        summary: name,
        leading: picture == null ? null : SpriteView(picture),
        marks: marks,
        muted: muted,
      );
    }
    final String text = value is String
        ? value
        : _string(textKey == null ? null : map[textKey]);
    final List<String> missing = preview
        ? glossLineMissingAnimationRefs(
            text,
            line.workspace.store.workspaceAnimations,
          )
        : const <String>[];
    final String plain = preview ? plainText(line, text).trim() : text;
    return EntryLook(
      plain.isEmpty ? huiText('Empty') : plain,
      drawn: preview && text.isNotEmpty && !muted
          ? DrawnLine(text, context: line)
          : null,
      muted: muted || text.isEmpty,
      marks: <Widget>[
        for (final String reference in missing)
          WorkMark(
            huiText('missing {reference}', <String, Object?>{
              'reference': reference,
            }),
            tone: WorkTone.warning,
            icon: ArcaneIcon.triangleAlert,
          ),
        ...marks,
      ],
    );
  }
}

/// What a line of a hologram can be.
enum _LineKind {
  text('text', Words('Text')),
  item('item', Words('Item')),
  block('block', Words('Block')),
  entity('entity', Words('Entity')),
  head('head', Words('Player head'));

  const _LineKind(this.key, this.label);

  final String key;
  final Words label;

  static _LineKind of(Object? line) => line is Map<String, Object?>
      ? _LineKind.values.firstWhere(
          (_LineKind kind) => line.containsKey(kind.key),
          orElse: () => _LineKind.text,
        )
      : _LineKind.text;

  Object get fresh => switch (this) {
    text => '',
    item => <String, Object?>{'type': 'item', 'item': 'stone'},
    block => 'minecraft:stone',
    entity => 'minecraft:parrot',
    head => '%player_name%',
  };

  /// The name of what it shows, and its picture.
  (String, String?) shown(PropertyContext line) {
    final Object? value = line.value(JsonPath.document.key(key));
    final (Catalog catalog, String name) = switch (value) {
      {'item': final String id} => (
        value['type'] == 'customItem' ? Catalog.customItems : Catalog.items,
        id,
      ),
      final String name => (
        switch (this) {
          block => Catalog.blocks,
          entity => Catalog.entities,
          head => Catalog.players,
          _ => Catalog.items,
        },
        name,
      ),
      _ => (Catalog.items, ''),
    };
    return (
      name,
      this == head
          ? null
          : NameSource(line.session, line.workspace, catalog).pictureOf(name),
    );
  }

  /// The settings of what stands in the place of the text.
  List<RowSpec> get rows => switch (this) {
    text => const <RowSpec>[],
    item => const <RowSpec>[
      IconRows(
        JsonPath('item'),
        Words('Item'),
        kinds: <IconKind>{IconKind.item, IconKind.customItem},
        optional: false,
        typeLabel: Words('Source'),
      ),
    ],
    block => const <RowSpec>[
      PickRow(JsonPath('block'), Words('Block'), catalog: Catalog.blocks),
    ],
    entity => const <RowSpec>[
      PickRow(JsonPath('entity'), Words('Entity'), catalog: Catalog.entities),
    ],
    head => const <RowSpec>[
      PickRow(
        JsonPath('head'),
        Words('Player'),
        catalog: Catalog.players,
        free: true,
      ),
    ],
  };
}

class _LineBody extends StatelessWidget {
  const _LineBody({
    required this.spec,
    required this.line,
    required this.text,
    required this.index,
    required this.tools,
  });

  final LinesRow spec;
  final PropertyContext line;
  final JsonPath text;
  final int index;
  final EntryTools tools;

  @override
  Widget build(BuildContext context) {
    final _LineKind kind = spec._kindOf(line);
    final List<RowSpec> rows = <RowSpec>[
      if (spec.icons) const _LineKindRow(),
      if (kind != _LineKind.text)
        ...kind.rows
      else if (spec._hasText(line))
        _LineTextRow(text, spec, index, tools),
      ...spec.lineRows,
    ];
    return InnerRows(
      line,
      <RowSpec>[
        ...rows,
        ...otherKeys(line, <String>{
          for (final RowSpec row in rows)
            for (final JsonPath path in row.paths)
              if (path.steps.firstOrNull case final String key) key,
          kind.key,
        }),
      ],
      depth: 1,
      owner: spec,
    );
  }
}

/// Text or an icon. The scale and the condition of a line stay when it
/// changes.
final class _LineKindRow extends RowSpec {
  const _LineKindRow() : super(JsonPath.document, const Words('Type'));

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final Object? value = context.value(path);
        final Map<String, Object?> map = value is Map<String, Object?>
            ? value
            : <String, Object?>{'text': value ?? ''};
        final _LineKind now = _LineKind.of(map);
        return TypeSelect<_LineKind>(
          id: edit.id,
          label: edit.label,
          value: now,
          locked: edit.locked,
          options: <(_LineKind, Words)>[
            for (final _LineKind kind in _LineKind.values) (kind, kind.label),
          ],
          onChosen: (_LineKind next) {
            KeptValues.keep(context, now.key, map[now.key]);
            final Object fresh = KeptValues.of(context, next.key) ?? next.fresh;
            final Map<String, Object?> rest = <String, Object?>{
              for (final MapEntry<String, Object?> entry in map.entries)
                if (entry.key != now.key) entry.key: entry.value,
            };
            edit.refuse(
              edit.write(
                next == _LineKind.text && rest.isEmpty
                    ? fresh
                    : <String, Object?>{next.key: fresh, ...rest},
              ),
            );
          },
        );
      });
}

/// The text of a line. Enter starts the next one, Backspace in an empty one
/// deletes it, and the arrow keys go to the ones around it.
final class _LineTextRow extends RowSpec {
  const _LineTextRow(JsonPath path, this.lines, this.index, this.tools)
    : super(path, const Words('Text'));

  final LinesRow lines;
  final int index;
  final EntryTools tools;

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => _LineField(row: this, edit: edit),
    wide: true,
  );
}

class _LineField extends StatefulWidget {
  const _LineField({required this.row, required this.edit});

  final _LineTextRow row;
  final RowEdit edit;

  @override
  State<_LineField> createState() => _LineFieldState();
}

class _LineFieldState extends State<_LineField> {
  final CaretControl _control = CaretControl();

  bool _key(KeyPress press, String text) {
    final EntryTools tools = widget.row.tools;
    final int index = widget.row.index;
    if (widget.row.lines.preview && InsertButton.keys(_control)(press)) {
      return true;
    }
    if (KeyTable.of('next-entry').key.matches(press)) {
      tools.insert(index + 1, '');
      return true;
    }
    if (press.shift || press.control || press.alt || press.meta) return false;
    switch (press.key) {
      case BoxKey.enter when !text.contains('\n'):
        tools.insert(index + 1, '');
      case BoxKey.backspace when (_control.value?.text ?? text).isEmpty:
        tools.remove(index, then: index == 0 ? 0 : index - 1);
      case BoxKey.arrowUp when !text.contains('\n') && index > 0:
        tools.open(index - 1);
      case BoxKey.arrowDown
          when !text.contains('\n') && index < tools.length - 1:
        tools.open(index + 1);
      default:
        return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final RowEdit edit = widget.edit;
    final PropertyContext line = edit.context;
    final String text = LinesRow._string(line.value(widget.row.path));
    final bool preview = widget.row.lines.preview;
    final Widget field = EditField(
      id: edit.id,
      label: huiText('Line {number}', <String, Object?>{
        'number': widget.row.index + 1,
      }),
      value: text,
      code: !preview,
      playerText: preview,
      locked: edit.locked,
      control: _control,
      maxLines: text.contains('\n') ? 8 : 1,
      onRefused: edit.refuse,
      onText: edit.write,
      onKey: edit.locked ? null : (KeyPress press) => _key(press, text),
    );
    final List<String> missing = preview
        ? glossLineMissingAnimationRefs(
            text,
            line.workspace.store.workspaceAnimations,
          )
        : const <String>[];
    return FieldBox(
      field,
      tools: <Widget>[
        if (preview && !edit.locked) InsertButton(control: _control),
      ],
      under: <Widget>[
        if (missing.isNotEmpty)
          WorkNotices(
            <WorkNotice>[
              for (final String reference in missing)
                WorkNotice(
                  id: 'missing-$reference',
                  tone: WorkTone.warning,
                  text: huiText(
                    'No animation is called "{name}"',
                    <String, Object?>{
                      'name': reference.substring(
                        glossAnimationFunctionPrefix.length,
                      ),
                    },
                  ),
                ),
            ],
            more: KitWords.more,
            less: huiText('Less'),
          ),
      ],
    );
  }
}
