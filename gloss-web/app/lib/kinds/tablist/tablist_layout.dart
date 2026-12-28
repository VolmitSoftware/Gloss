/// The grid of the tab list: how many cells it has and what stands in them.
library;

import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_tab_layout.dart';
import '../../property/json_path.dart';
import '../../property/looks.dart' show freeName;
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/specs.dart';
import '../../value/value_rows.dart';
import '../entity_overlays/token_text_row.dart';
import '../scoreboard/game_text.dart' show plainGlossText;
import 'tablist_rows.dart';

/// What `$player` and `$group` stand for in the drawing under a field.
const Map<String, String> tablistNameTokens = <String, String>{
  r'$player': 'Cyberpwn',
  r'$group': 'owner',
};

/// Default has its values in `layout` itself, beside the switch and the other
/// looks. A look has them in its `presentation`.
final LookSpec tablistLayouts = LookSpec(
  id: 'layout',
  label: const Words('Layout'),
  list: const JsonPath('layout.variants'),
  defaults: const JsonPath('layout'),
  sampleCondition: "viewer.world == 'world_nether'",
  copied: const <JsonPath>[_slots, _sectionList, _skinMap],
  below: <PartGroup>[_cells, _sections, _skins],
  page: const PageSpec(
    <GroupSpec>[
      GroupSpec(
        id: 'grid',
        label: Words('Layout'),
        open: true,
        rows: <RowSpec>[EntriesRow(JsonPath('entries'), Words('Entries'))],
      ),
    ],
    known: <JsonPath>[
      _slots,
      _sectionList,
      _skinMap,
      JsonPath('presentation.slots'),
      JsonPath('presentation.sections'),
      JsonPath('presentation.skins'),
    ],
  ),
);

const JsonPath _slots = JsonPath('slots');
const JsonPath _sectionList = JsonPath('sections');
const JsonPath _skinMap = JsonPath('skins');

/// Where the values of a look stand, seen from it.
JsonPath _valuesOf(PropertyContext look) => look.part.key == LookSpec.defaultKey
    ? JsonPath.document
    : const JsonPath('presentation');

/// The list [name] of a look in Contents.
PartGroup _list(
  JsonPath name, {
  required String id,
  required Words label,
  required Words one,
  required IconData icon,
  required PartLine Function(PropertyContext part) line,
  required PageSpec page,
  required String? Function(PropertyContext look, JsonPath list) add,
  bool ordered = true,
}) => PartGroup(
  id: id,
  label: label,
  list: const JsonPath('presentation').join(name),
  ordered: ordered,
  line: line,
  page: (PropertyContext _) => page,
  entries: (PropertyContext look) {
    final JsonPath list = _valuesOf(look).join(name);
    final Set<String> seen = <String>{};
    return switch (look.value(list)) {
      final List<Object?> entries => <PartEntry>[
        for (final (int index, Object? entry) in entries.indexed)
          (
            // Two can have the same id while somebody types.
            key: switch (entry) {
              {'id': final String id} when id.isNotEmpty && seen.add(id) => id,
              _ => '$index',
            },
            path: list.at(index),
          ),
      ],
      final Map<String, Object?> entries => <PartEntry>[
        for (final String key in entries.keys) (key: key, path: list.key(key)),
      ],
      _ => const <PartEntry>[],
    };
  },
  add: <PartAdd>[
    PartAdd.by(
      one,
      icon: icon,
      run: (PropertyContext look) => add(look, _valuesOf(look).join(name)),
    ),
  ],
);

/// Answers [key] when the document took the change.
String? _added(PropertyContext look, String? refused, String key) {
  if (refused == null) return key;
  look.session.messages.problem(refused);
  return null;
}

GlossTabPresentation _presentation(PropertyContext look) {
  try {
    return GlossTabPresentation.fromJson(
      look.value(_valuesOf(look)) ?? <String, Object?>{},
    );
  } on FormatException {
    return GlossTabPresentation();
  }
}

/// Free cells below each other: the first [most] that there are, else the
/// longest run. The first cell alone when nothing is free.
({int column, int row, int rows}) _free(GlossTabPresentation layout, int most) {
  final Set<(int, int)> taken = <(int, int)>{
    for (final GlossTabSlot slot in layout.slots) (slot.column, slot.row),
    for (final GlossTabSection section in layout.sections)
      for (int column = 0; column < section.columns; column++)
        for (int row = 0; row < section.rows; row++)
          (section.column + column, section.row + row),
  };
  ({int column, int row, int rows}) best = (column: 0, row: 0, rows: 0);
  for (int column = 0; column < layout.columns; column++) {
    // The last column can be shorter than the others.
    final int end = math.min(
      layout.rows,
      layout.entries - column * layout.rows,
    );
    for (int row = 0; row < end; row++) {
      int rows = 0;
      while (rows < most &&
          row + rows < end &&
          !taken.contains((column, row + rows))) {
        rows++;
      }
      if (rows > best.rows) best = (column: column, row: row, rows: rows);
      if (rows == most) return best;
    }
  }
  return best.rows == 0 ? (column: 0, row: 0, rows: 1) : best;
}

const JsonPath _column = JsonPath('column');
const JsonPath _row = JsonPath('row');

const NumberRow _columnRow = NumberRow(
  _column,
  Words('Column'),
  rule: NumberRule(min: 0, max: 3, whole: true),
);
const NumberRow _rowRow = NumberRow(
  _row,
  Words('Row'),
  rule: NumberRule(min: 0, max: 19, whole: true),
);
const SwitchRow _hatRow = SwitchRow(
  JsonPath('hat'),
  Words('Hat'),
  fallback: true,
);
const SkinRow _skinRow = SkinRow(JsonPath('skin'), Words('Skin'));

/// The sign of the unit, in every language the same.
const String _milliseconds = 'ms';

final PartGroup _cells = _list(
  _slots,
  id: 'cells',
  label: const Words('Cells'),
  one: const Words('Cell'),
  icon: ArcaneIcon.square,
  line: (PropertyContext cell) {
    final String text = plainGlossText(cell.text(const JsonPath('text')));
    return PartLine(
      text.trim().isEmpty
          ? huiText('Fixed cell {index}', <String, Object?>{
              'index': (cell.root.last! as int) + 1,
            })
          : text,
      note: '${cell.number(_column).round()}, ${cell.number(_row).round()}',
      icon: ArcaneIcon.square,
    );
  },
  page: const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'cell',
      label: Words('Cell'),
      open: true,
      rows: <RowSpec>[
        TextRow(JsonPath('text'), Words('Text'), preview: true),
        _columnRow,
        _rowRow,
        _skinRow,
        _hatRow,
        NumberRow(
          JsonPath('ping'),
          Words('Ping'),
          unit: Words(_milliseconds),
          rule: NumberRule(min: -1, max: 10000, whole: true, optional: true),
        ),
      ],
    ),
  ]),
  add: (PropertyContext look, JsonPath list) {
    final GlossTabPresentation layout = _presentation(look);
    final (:int column, :int row, rows: _) = _free(layout, 1);
    final int at = layout.slots.length;
    return _added(
      look,
      look.document.insert(
        look.root.join(list),
        at,
        GlossTabSlot(column: column, row: row).toJson(),
        step: 'add cell',
      ),
      '$at',
    );
  },
);

final PartGroup _sections = _list(
  _sectionList,
  id: 'sections',
  label: const Words('Sections'),
  one: const Words('Section'),
  icon: ArcaneIcon.rows3,
  line: (PropertyContext section) => PartLine(
    partName(section),
    note:
        '${section.number(const JsonPath('columns'), 1).round()} × '
        '${section.number(const JsonPath('rows'), 20).round()}',
    icon: ArcaneIcon.rows3,
  ),
  page: const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'players',
      label: Words('Section'),
      open: true,
      rows: <RowSpec>[
        NameRow.id(),
        ConditionRow(JsonPath('filter'), Words('Filter')),
        SwitchRow(JsonPath('includeNpcs'), Words('Include NPCs')),
        FormatRow(JsonPath('format'), Words('Format')),
        _skinRow,
        _hatRow,
      ],
    ),
    GroupSpec(
      id: 'place',
      label: Words('Position'),
      open: true,
      rows: <RowSpec>[
        _columnRow,
        _rowRow,
        NumberRow(
          JsonPath('columns'),
          Words('Columns'),
          rule: NumberRule(min: 1, max: 4, whole: true),
        ),
        NumberRow(
          JsonPath('rows'),
          Words('Rows'),
          rule: NumberRule(min: 1, max: 20, whole: true),
        ),
      ],
    ),
    GroupSpec(
      id: 'sort',
      label: Words('Sort'),
      count: JsonPath('sort'),
      rows: <RowSpec>[SortRow(JsonPath('sort'), Words('Sort'))],
    ),
    GroupSpec(
      id: 'overflow',
      label: Words('Overflow'),
      rows: <RowSpec>[
        ChoiceRow(
          JsonPath('overflow'),
          Words('Overflow'),
          options: <Choice>[('hide', Words('Hide')), ('count', Words('Count'))],
        ),
        TokenTextRow(
          JsonPath('overflowFormat'),
          Words('Overflow text'),
          tokens: <String, String>{'{count}': '12'},
          shownWhen: _counts,
        ),
      ],
    ),
  ]),
  add: (PropertyContext look, JsonPath list) {
    final GlossTabPresentation layout = _presentation(look);
    final (:int column, :int row, :int rows) = _free(
      layout,
      math.max(1, layout.rows),
    );
    final String id = freeName('players', <String>{
      for (final GlossTabSection section in layout.sections) section.id,
    });
    return _added(
      look,
      look.document.insert(
        look.root.join(list),
        layout.sections.length,
        GlossTabSection(id: id, column: column, row: row, rows: rows).toJson(),
        step: 'add section',
      ),
      id,
    );
  },
);

/// A text for the rest is kept while nothing counts them.
bool _counts(PropertyContext section) =>
    section.advanced || section.text(const JsonPath('overflow')) == 'count';

final PartGroup _skins = _list(
  _skinMap,
  id: 'skins',
  label: const Words('Skins'),
  one: const Words('Skin'),
  icon: ArcaneIcon.user,
  ordered: false,
  line: (PropertyContext skin) =>
      PartLine('${skin.root.last}', icon: ArcaneIcon.user),
  page: const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'skin',
      label: Words('Skin'),
      open: true,
      rows: <RowSpec>[
        NameRow.key(check: _isSkinName, rename: _renameSkin),
        TextAreaRow(JsonPath('value'), Words('Value'), code: true),
        SignatureRow(JsonPath('signature'), Words('Signature')),
      ],
    ),
  ]),
  add: (PropertyContext look, JsonPath list) {
    final String name = freeName(
      'skin',
      _presentation(look).skins.keys.toSet(),
    );
    return _added(
      look,
      look.document.write(
        look.root.join(list).key(name),
        GlossTabSkin().toJson(),
        step: 'add skin',
      ),
      name,
    );
  },
);

final RegExp _skinName = RegExp(r'^[\p{L}\p{Nd}._-]+$', unicode: true);

String? _isSkinName(String name) => _skinName.hasMatch(name)
    ? null
    : huiText(
        'Use a nonempty identifier containing letters, numbers, dots, hyphens or underscores.',
      );

/// Gives a skin another name. The cells and sections of the same
/// look that wear it follow.
String? _renameSkin(PropertyContext skin, String from, String to) {
  final JsonPath look = skin.root.parent!.parent!;
  Object? follow(Object? list) => list is! List<Object?>
      ? list
      : <Object?>[
          for (final Object? entry in list)
            entry is Map<String, Object?> && entry['skin'] == from
                ? <String, Object?>{...entry, 'skin': to}
                : entry,
        ];
  return skin.document.change(
    (Map<String, Object?> document) => jsonChanged(document, look, (
      Object? presentation,
    ) {
      if (presentation is! Map<String, Object?>) return null;
      return <String, Object?>{
        for (final MapEntry<String, Object?> value in presentation.entries)
          value.key: switch ((value.key, value.value)) {
            ('skins', final Map<String, Object?> skins) => <String, Object?>{
              for (final MapEntry<String, Object?> one in skins.entries)
                one.key == from ? to : one.key: one.value,
            },
            ('slots' || 'sections', final Object? list) => follow(list),
            (_, final Object? other) => other,
          },
      };
    }),
    step: 'rename skin',
  );
}
