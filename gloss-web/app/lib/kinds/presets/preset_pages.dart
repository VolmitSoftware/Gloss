import 'package:arcane_ui/arcane_ui.dart';

import '../../config/gloss_json_schema.dart';
import '../../logic/document_presets.dart';
import '../../logic/json_schema.dart';
import '../../property/document_editor.dart' show PlacedIssue;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/model_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/rows/raw_rows.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../flow_map/panel_rows.dart' show PanelRow;
import '../flow_map/world_panel.dart' show worldPanelPage;
import '../kinds.dart';
import 'preset_document.dart';
import 'preset_rows.dart';

/// The default values of a collection as the settings of its kind.
PageSpec collectionPage(PropertyContext part) {
  final JsonPath values = presetValues(presetPlaceOf(part.part));
  final Object? stored = part.value(values);
  if (stored != null && stored is! Map<String, Object?>) return _raw(values);
  final _KindPage page = _KindPage.of(part);
  final GroupSpec? others = _others(page, stored, values);
  final PageSpec known = page.at(values);
  return others == null ? known : known.and(<GroupSpec>[others]);
}

/// A preset: what it extends and the settings of its kind.
PageSpec presetPage(PropertyContext part) {
  final Object? stored = part.value(JsonPath.document);
  if (stored is! Map<String, Object?>) return _raw(JsonPath.document);
  final Object? values = stored['values'];
  return values == null || values is Map<String, Object?>
      ? _KindPage.of(part).ofPreset
      : PageSpec(<GroupSpec>[_heading, ..._raw(_values).groups]);
}

const JsonPath _values = JsonPath('values');

final GroupSpec _heading = GroupSpec(
  id: 'preset',
  label: const Words('Preset'),
  open: true,
  rows: <RowSpec>[
    FactRow(const Words('Name'), (PropertyContext preset) => preset.part.key),
    const ExtendsRow(),
  ],
);

/// Something else stands where the values belong.
PageSpec _raw(JsonPath at) => PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'value',
    label: const Words('Value'),
    open: true,
    rows: <RowSpec>[RawRow(at, const Words('Value'))],
  ),
]);

/// The default values that no setting of the kind shows. Those of a preset
/// are on its page anyway.
GroupSpec? _others(_KindPage page, Object? stored, JsonPath values) {
  final List<JsonPath> found = <JsonPath>[];
  void look(Object? value, JsonPath at) {
    if (value is! Map<String, Object?>) return;
    for (final MapEntry<String, Object?> entry in value.entries) {
      final JsonPath path = at.key(entry.key);
      if (page.shown.any((JsonPath shown) => shown.contains(path))) continue;
      page.shown.any((JsonPath shown) => path.contains(shown)) &&
              entry.value is Map<String, Object?>
          ? look(entry.value, path)
          : found.add(path);
    }
  }

  look(stored, JsonPath.document);
  return found.isEmpty
      ? null
      : GroupSpec(
          id: 'other',
          label: const Words('Other keys'),
          advanced: true,
          base: values,
          rows: <RowSpec>[
            for (final JsonPath path in found)
              RawRow(path, Words(path.text), advanced: true),
          ],
        );
}

/// The settings of one kind for the pages of its presets: those of the
/// document, those of its look Default, and what Contents lists as JSON.
final class _KindPage {
  _KindPage._(this.kind, PropertyContext part) {
    if (kind == WorkspaceDocKind.panel) {
      _take(worldPanelPage.groups);
    } else {
      final KindSpec spec = specOf(kind);
      _take(spec.page.groups);
      for (final PartGroup group in spec.groups) {
        _takeLook(group, part, named: group.id != spec.looks?.id);
      }
      for (final PartGroup group in spec.groups) {
        if (!group.list.isDocument) _takeList(group.list, group.label);
      }
      if (_model case final GlossJsonObject model) {
        _takeRest(model, JsonPath.document);
      }
    }
    if (_lists.isNotEmpty) {
      _groups.add(
        GroupSpec(id: 'contents', label: const Words('Contents'), rows: _lists),
      );
    }
  }

  static final Map<WorkspaceDocKind, _KindPage> _known =
      <WorkspaceDocKind, _KindPage>{};

  static _KindPage of(PropertyContext part) {
    final WorkspaceDocKind kind =
        presetKinds[presetPlaceOf(part.part).collection]!;
    return _known[kind] ??= _KindPage._(kind, part);
  }

  final WorkspaceDocKind kind;
  late final GlossJsonObject? _model = glossJsonSchemaFor(kind.name);

  /// What the page shows, seen from the values.
  final List<JsonPath> shown = <JsonPath>[];
  final List<GroupSpec> _groups = <GroupSpec>[];
  final List<RowSpec> _lists = <RowSpec>[];

  late final PageSpec ofPreset = PageSpec(<GroupSpec>[
    _heading,
    ...at(_values).groups,
  ]);

  final Map<JsonPath, PageSpec> _pages = <JsonPath, PageSpec>{};

  /// The page for values that stand at [values] in the part.
  PageSpec at(JsonPath values) => _pages[values] ??= PageSpec(<GroupSpec>[
    for (final GroupSpec group in _groups) _inherited(group, values),
  ]);

  GroupSpec _inherited(GroupSpec group, JsonPath values) {
    PresetContext seen(PropertyContext page) =>
        PresetContext(page, root: group.base);
    return GroupSpec(
      id: '${kind.name}-${group.id}',
      label: group.label,
      open: group.open,
      advanced: group.advanced,
      count: group.count,
      base: values.join(group.base),
      shownWhen: switch (group.shownWhen) {
        final bool Function(PropertyContext) shown => (
          PropertyContext page,
        ) => shown(seen(page)),
        null => null,
      },
      actions: <GroupAction>[
        for (final GroupAction action in group.actions)
          GroupAction(
            action.label,
            action.icon,
            (PropertyContext page) => action.run(seen(page)),
            offWhen: (PropertyContext page) => action.offWhen?.call(seen(page)),
          ),
      ],
      rows: <RowSpec>[
        for (final RowSpec row in group.rows) InheritedRow(row, group.base),
      ],
    );
  }

  void _take(
    Iterable<GroupSpec> groups, {
    JsonPath root = JsonPath.document,
    String id = '',
    Words? label,
  }) {
    for (final GroupSpec group in groups) {
      final JsonPath base = root.join(group.base);
      final List<RowSpec> rows = <RowSpec>[
        for (final RowSpec row in group.rows)
          if (_isValue(base, row)) row is PanelRow ? row.row : row,
      ];
      if (rows.isEmpty) continue;
      for (final RowSpec row in rows) {
        shown.addAll(row.paths.map(base.join));
      }
      _groups.add(
        GroupSpec(
          id: '$id${group.id}',
          label: label ?? group.label,
          rows: rows,
          open: group.open,
          advanced: group.advanced,
          actions: group.actions,
          shownWhen: group.shownWhen,
          count: group.count,
          base: base,
        ),
      );
    }
  }

  /// Facts are about one document, and so are its id and its preset.
  bool _isValue(JsonPath base, RowSpec row) =>
      row.paths.isNotEmpty &&
      row.paths.every((JsonPath path) {
        final JsonPath place = base.join(path);
        return !place.isDocument &&
            !DocumentPresets.identity.contains(place.text) &&
            !shown.any((JsonPath other) => other.contains(place));
      });

  /// The settings of the look Default, when [group] is a list of looks.
  void _takeLook(PartGroup group, PropertyContext part, {required bool named}) {
    final PropertyContext values = PresetContext(part);
    final PartEntry? first = group.entries?.call(values).firstOrNull;
    if (first == null || first.key != LookSpec.defaultKey) return;
    final PageSpec page = group.page(
      PresetContext(
        part,
        root: first.path,
        part: PartRef(group.id, LookSpec.defaultKey),
      ),
    );
    _take(
      page.groups,
      root: first.path,
      id: '${group.id}-',
      label: named && page.groups.length == 1 ? group.label : null,
    );
    for (final PartGroup below in group.below) {
      _takeList(first.path.join(below.list), below.label);
    }
  }

  /// A list that every look has can stand somewhere else in the look Default,
  /// and then the JSON model has the right place.
  void _takeList(JsonPath path, Words label) {
    if (shown.any((JsonPath other) => other.contains(path)) ||
        _model != null && path.field(_model, null) == null) {
      return;
    }
    shown.add(path);
    _lists.add(RawRow(path, label));
  }

  /// What the JSON model has and nothing above shows.
  void _takeRest(GlossJsonObject model, JsonPath at) {
    for (final GlossJsonField field in model.fields) {
      final JsonPath path = at.key(field.key);
      if (field.legacy ||
          DocumentPresets.identity.contains(path.text) ||
          shown.any((JsonPath other) => other.contains(path))) {
        continue;
      }
      if (!shown.any((JsonPath other) => path.contains(other))) {
        shown.add(path);
        _lists.add(modelRow(field, path));
      } else if (field.node case final GlossJsonObject node) {
        _takeRest(node, path);
      }
    }
  }
}

/// A row of a kind that reads and writes values of a preset. While nothing is
/// written it shows what the preset inherits, and Reset goes back to that.
final class InheritedRow extends RowSpec {
  const InheritedRow(this.row, this.base) : super(JsonPath.document, null);

  final RowSpec row;

  /// Where the group of [row] stands in the values.
  final JsonPath base;

  PresetContext _seen(PropertyContext page) => PresetContext(page, root: base);

  @override
  JsonPath get path => row.path;
  @override
  Words? get label => row.label;
  @override
  String? get help => row.help;
  @override
  bool get advanced => row.advanced;
  @override
  List<JsonPath> get paths => row.paths;
  @override
  bool Function(PropertyContext context)? get shownWhen =>
      switch (row.shownWhen) {
        final bool Function(PropertyContext) shown => (
          PropertyContext page,
        ) => shown(_seen(page)),
        null => null,
      };

  @override
  Object? watch(PropertyContext context) {
    final PresetContext seen = _seen(context);
    return <Object?>[
      row.watch(seen),
      for (final JsonPath path in paths)
        seen.document.ownDefault(base.join(path)),
    ];
  }

  @override
  Widget build(PropertyContext context) => _Inherited(
    row,
    _seen(context),
    presetValues(presetPlaceOf(context.part)),
  );
}

class _Inherited extends StatelessWidget {
  const _Inherited(this.row, this.seen, this.values);

  final RowSpec row;
  final PresetContext seen;
  final JsonPath values;

  /// A setting that somebody asked for and a problem are named by their place
  /// in the file. The rows of the kind only know the place in the values.
  @override
  Widget build(BuildContext context) {
    final LitPath? lit = LitPath.of(context);
    final RowProblems? around = RowProblems.of(context);
    return LitPath(
      path: lit?.path?.from(values),
      number: lit?.number ?? 0,
      child: RowProblems(
        row: row,
        issues: <PlacedIssue>[
          for (final PlacedIssue placed
              in around?.issues ?? const <PlacedIssue>[])
            if (placed.path.from(values) case final JsonPath path)
              (path: path, issue: placed.issue),
        ],
        alone: around?.alone ?? false,
        child: row.build(seen),
      ),
    );
  }
}
