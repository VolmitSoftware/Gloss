import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../logic/cards/card_targets.dart';
import '../logic/number_value.dart';
import '../logic/preview_card_scene.dart' show buildCardScene;
import '../model/particle_layer.dart' show GlossParticleLayer;
import '../model/preview_doc.dart' show HuiPreviewDoc;
import '../property/add_button.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/edit_field.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import 'catalog.dart';
import 'color_row.dart';
import 'condition_row.dart';
import 'entry_list.dart';
import 'fold_row.dart';
import 'inner_rows.dart';
import 'pick_row.dart';

const JsonPath targetScope = JsonPath('target.scope');
const JsonPath targetComponent = JsonPath('target.component');
const JsonPath shapeType = JsonPath('geometry.type');
const JsonPath particleKey = JsonPath('particle.key');

Object? newParticleLayer(String id) => GlossParticleLayer(id: id).toJson();

const List<Choice> _shapes = <Choice>[
  ('point', Words('Point')),
  ('line', Words('Line')),
  ('polyline', Words('Polyline')),
  ('outline', Words('Frame outline')),
  ('filledPlane', Words('Filled plane')),
  ('cuboid', Words('Cuboid')),
  ('letterBounds', Words('Letter boxes')),
  ('glyphOutline', Words('Glyph outlines')),
  ('glyphFill', Words('Glyph fill')),
];

String shapeName(String type) => _shapes
    .where((Choice shape) => shape.$1 == type)
    .map((Choice shape) => shape.$2.text)
    .firstWhere((String name) => true, orElse: () => type);

bool Function(PropertyContext) _targets(String scope) =>
    (PropertyContext layer) => layer.text(targetScope) == scope;

bool Function(PropertyContext) _shaped(Set<String> types) =>
    (PropertyContext layer) => types.contains(layer.text(shapeType));

String _bareKey(PropertyContext layer) =>
    layer.text(particleKey).replaceFirst('minecraft:', '');

bool _isDust(PropertyContext layer) => _bareKey(layer) == 'dust';
bool _isTrail(PropertyContext layer) => _bareKey(layer) == 'trail';
bool _hasColor(PropertyContext layer) => _isDust(layer) || _isTrail(layer);

Map<String, Object?> _object(PropertyContext layer, String key) =>
    switch (layer.value(JsonPath.document.key(key))) {
      final Map<String, Object?> map => map,
      _ => const <String, Object?>{},
    };

/// The first component of the open menu, or the first element of the open card.
String _first(PropertyContext layer) {
  if (layer.workspace.store.previewDoc case final HuiPreviewDoc card) {
    return cardTargetSpots(
          buildCardScene(card, layer.workspace.store.previewSim.sim),
        )
        .where((CardTargetSpot spot) => spot.element != null)
        .map((CardTargetSpot spot) => spot.target)
        .firstWhere((String target) => true, orElse: () => 'element-0');
  }
  return switch (layer.document.read(const JsonPath('components[0].id'))) {
    final String id => id,
    _ => 'component-id',
  };
}

/// What a layer is drawn around. Only the names of the chosen target stay in
/// the file.
String? _writeScope(PropertyContext layer, Object? scope) {
  final Map<String, Object?> old = _object(layer, 'target');
  return layer.document.write(
    layer.root.join(const JsonPath('target')),
    <String, Object?>{
      for (final MapEntry<String, Object?> entry in old.entries)
        if (!const <String>{'name', 'component', 'line'}.contains(entry.key))
          entry.key: entry.value,
      'scope': scope,
      if (scope == 'span') 'name': old['name'] ?? 'highlight',
      if (scope == 'component') 'component': old['component'] ?? _first(layer),
      if (scope == 'line') 'line': old['line'] ?? 1,
    },
    step: 'change target',
  );
}

/// A line needs its ends, and a polyline its first two points.
String? _writeShape(PropertyContext layer, Object? type) {
  final Map<String, Object?> old = _object(layer, 'geometry');
  final Object? points = old['points'];
  const List<Object?> start = <Object?>[0, 0, 0], end = <Object?>[1, 0, 0];
  return layer.document.write(
    layer.root.join(const JsonPath('geometry')),
    <String, Object?>{
      ...old,
      'type': type,
      if (type == 'line') ...<String, Object?>{
        'from': old['from'] ?? start,
        'to': old['to'] ?? end,
      },
      if (type == 'polyline' && (points is! List<Object?> || points.length < 2))
        'points': <Object?>[start, end],
    },
    step: 'change shape',
  );
}

/// Colour, size and travel belong to particles that have them.
String? _writeParticle(PropertyContext layer, Object? key) {
  final Map<String, Object?> old = _object(layer, 'particle');
  final String bare = '$key'.replaceFirst('minecraft:', '');
  final bool dust = bare == 'dust', trail = bare == 'trail';
  return layer.document.write(
    layer.root.join(const JsonPath('particle')),
    <String, Object?>{
      for (final MapEntry<String, Object?> entry in old.entries)
        if (!const <String>{
          'color',
          'size',
          'travel',
          'durationTicks',
        }.contains(entry.key))
          entry.key: entry.value,
      'key': key,
      if (dust || trail) 'color': old['color'] ?? '#ffffff',
      if (dust) 'size': old['size'] ?? 1,
      if (trail) ...<String, Object?>{
        'travel': old['travel'] ?? <Object?>[0, 0, 0],
        'durationTicks': old['durationTicks'] ?? 20,
      },
    },
    step: 'change particle',
  );
}

const List<Choice> _scopes = <Choice>[
  ('projection', Words('Projection')),
  ('component', Words('Component')),
  ('text', Words('Text')),
  ('line', Words('Text line')),
  ('span', Words('Named text span')),
  ('label', Words('Label')),
  ('model', Words('Model')),
  ('local', Words('Local geometry')),
];

/// What a layer is drawn around, without those of [never], around which the
/// server draws nothing.
ChoiceRow particleTargetRow(Set<String> never) => ChoiceRow(
  targetScope,
  const Words('Target'),
  onWrite: _writeScope,
  options: <Choice>[
    for (final Choice scope in _scopes)
      if (!never.contains(scope.$1)) scope,
  ],
);

const Set<String> _flat = <String>{'outline', 'filledPlane', 'cuboid'};

/// The settings of a layer, the ones that most people change first.
final List<RowSpec> particleLayerRows = <RowSpec>[
  const TextRow.id(),
  const ConditionRow(JsonPath('show'), Words('Show condition'), advanced: true),
  particleTargetRow(const <String>{}),
  const _SpanRow(),
  PickRow(
    targetComponent,
    const Words('Component id'),
    catalog: Catalog.components,
    free: true,
    shownWhen: _targets('component'),
  ),
  NumberRow(
    const JsonPath('target.line'),
    const Words('Line'),
    rule: const NumberRule(min: 1, whole: true),
    shownWhen: _targets('line'),
  ),
  const ChoiceRow(
    shapeType,
    Words('Shape'),
    options: _shapes,
    onWrite: _writeShape,
  ),
  VectorRow(
    const JsonPath('geometry.from'),
    const Words('Start'),
    shownWhen: _shaped(const <String>{'line'}),
  ),
  VectorRow(
    const JsonPath('geometry.to'),
    const Words('End'),
    shownWhen: _shaped(const <String>{'line'}),
  ),
  const _PointsRow(),
  _MeasureRow(
    const JsonPath('geometry.width'),
    const Words('Width'),
    shownWhen: _shaped(_flat),
  ),
  _MeasureRow(
    const JsonPath('geometry.height'),
    const Words('Height'),
    shownWhen: _shaped(_flat),
  ),
  _MeasureRow(
    const JsonPath('geometry.depth'),
    const Words('Depth'),
    shownWhen: _shaped(const <String>{'cuboid'}),
  ),
  const ChoiceRow(
    JsonPath('placement.layer'),
    Words('Placement'),
    options: <Choice>[
      ('behind', Words('Behind')),
      ('front', Words('Front')),
      ('center', Words('Centered')),
    ],
  ),
  const PickRow(
    particleKey,
    Words('Particle'),
    catalog: Catalog.particles,
    free: true,
    onWrite: _writeParticle,
  ),
  const ColorRow(
    JsonPath('particle.color'),
    Words('Color'),
    shownWhen: _hasColor,
  ),
  const NumberRow(
    JsonPath('particle.size'),
    Words('Size'),
    rule: NumberRule(min: .01, max: 4, step: .05, decimals: 2),
    fallback: 1,
    shownWhen: _isDust,
  ),
  const VectorRow(
    JsonPath('particle.travel'),
    Words('Travel'),
    shownWhen: _isTrail,
  ),
  const TimeRow(
    JsonPath('particle.durationTicks'),
    Words('Duration'),
    rule: NumberRule(min: 1, max: 1200, whole: true),
    shownWhen: _isTrail,
  ),
  const NumberRow(
    JsonPath('particle.count'),
    Words('Count'),
    rule: NumberRule(min: 1, max: 64, whole: true),
    fallback: 1,
  ),
  const ChoiceRow(
    JsonPath('emission.pattern'),
    Words('Pattern'),
    options: <Choice>[
      ('steady', Words('Steady')),
      ('chase', Words('Chase')),
      ('pulse', Words('Pulse')),
      ('twinkle', Words('Twinkle')),
      ('scan', Words('Scan')),
      ('corners', Words('Corners')),
    ],
  ),
  const TimeRow(
    JsonPath('emission.intervalTicks'),
    Words('Interval'),
    rule: NumberRule(min: 1, max: 200, whole: true),
  ),
  FoldRow(RowsRow('more', const Words('More'), _rare)),
];

const List<RowSpec> _rare = <RowSpec>[
  NumberRow(
    JsonPath('viewDistance'),
    Words('View distance'),
    rule: NumberRule(min: 4, max: 128),
    unit: Words('blocks'),
  ),
  NumberRow(
    JsonPath('geometry.padding'),
    Words('Padding'),
    rule: NumberRule(min: 0, max: 16, step: .05),
    unit: Words('blocks'),
  ),
  NumberRow(
    JsonPath('geometry.spacing'),
    Words('Spacing'),
    rule: NumberRule(min: .02, max: 16, step: .05),
    unit: Words('blocks'),
  ),
  NumberRow(
    JsonPath('placement.depth'),
    Words('Distance'),
    rule: NumberRule(min: 0, max: 16, step: .01),
    unit: Words('blocks'),
  ),
  VectorRow(JsonPath('placement.offset'), Words('Offset')),
  NumberRow(
    JsonPath('particle.speed'),
    Words('Speed'),
    rule: NumberRule(min: 0, max: 10, step: .05),
  ),
  VectorRow(JsonPath('particle.spread'), Words('Spread')),
  TimeRow(
    JsonPath('emission.periodTicks'),
    Words('Cycle'),
    rule: NumberRule(min: 1, max: 72000, whole: true),
  ),
  NumberRow(
    JsonPath('emission.seed'),
    Words('Seed'),
    rule: NumberRule(whole: true),
  ),
  NumberRow(
    JsonPath('priority'),
    Words('Priority'),
    rule: NumberRule(min: -1000, max: 1000, whole: true),
  ),
];

/// Keys of a layer that have no control, for Advanced.
List<RowSpec> otherParticleKeys(PropertyContext layer) => <RowSpec>[
  ...otherKeys(layer, <String>{
    ..._known.keys,
    'id',
    'show',
    'viewDistance',
    'priority',
  }),
  for (final MapEntry<String, Set<String>> part in _known.entries)
    ...otherKeys(layer, part.value, at: JsonPath.document.key(part.key)),
];

const Map<String, Set<String>> _known = <String, Set<String>>{
  'target': <String>{'scope', 'name', 'component', 'line'},
  'geometry': <String>{
    'type',
    'from',
    'to',
    'points',
    'width',
    'height',
    'depth',
    'padding',
    'spacing',
  },
  'placement': <String>{'layer', 'depth', 'offset'},
  'particle': <String>{
    'key',
    'color',
    'size',
    'count',
    'spread',
    'speed',
    'travel',
    'durationTicks',
  },
  'emission': <String>{'intervalTicks', 'pattern', 'periodTicks', 'seed'},
};

/// The part of a text that a tag names.
final class _SpanRow extends RowSpec {
  const _SpanRow()
    : super(
        const JsonPath('target.name'),
        const Words('Name'),
        shownWhen: _isSpan,
      );

  static bool _isSpan(PropertyContext layer) =>
      layer.text(targetScope) == 'span';

  @override
  Widget build(PropertyContext context) {
    final String name = context.text(path);
    return PropertyRow(
      context,
      this,
      note: '<particles:${name.isEmpty ? 'highlight' : name}>text</particles>',
      (RowEdit edit) => EditField(
        id: edit.id,
        label: edit.label,
        value: name,
        placeholder: 'highlight',
        code: true,
        locked: edit.locked,
        onRefused: edit.refuse,
        onText: edit.write,
      ),
    );
  }
}

/// The points that a polyline goes through.
final class _PointsRow extends RowSpec {
  const _PointsRow()
    : super(
        const JsonPath('geometry.points'),
        const Words('Points'),
        shownWhen: _isPolyline,
      );

  static bool _isPolyline(PropertyContext layer) =>
      layer.text(shapeType) == 'polyline';

  static const RowSpec _place = VectorRow(JsonPath.document, Words('Position'));

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: labelOf(context, this),
      entry: 'point',
      empty: huiText('Nothing here yet'),
      least: 2,
      look: (PropertyContext point, int index) =>
          EntryLook(switch (point.value(JsonPath.document)) {
            final List<Object?> numbers => <String>[
              for (final Object? number in numbers)
                number is num ? formatNumber(number.toDouble()) : '$number',
            ].join(', '),
            final Object? other => '$other',
          }),
      body: (PropertyContext point, int index, EntryTools tools) =>
          InnerRows(point, const <RowSpec>[_place], depth: 2),
      add: (void Function(Object? value) add) => AddButton(
        huiText('Add point'),
        () => add(switch (context.value(path)) {
          [..., final List<Object?> last] => List<Object?>.of(last),
          _ => <Object?>[0, 0, 0],
        }),
      ),
    ),
  );
}

/// A measure that follows what the layer is drawn around, or has a number.
final class _MeasureRow extends RowSpec {
  const _MeasureRow(super.path, super.label, {super.shownWhen});

  static const NumberRule _rule = NumberRule(min: 0, max: 128, step: .05);

  @override
  Widget build(PropertyContext context) {
    final double? value = switch (context.value(path)) {
      final num number => number.toDouble(),
      _ => null,
    };
    return PropertyRow(
      context,
      this,
      hasControlId: value != null,
      (RowEdit edit) => StyledBox(
        styles: const <BoxStyle>[
          BoxStyle(
            display: BoxDisplay.flex,
            align: BoxAlign.center,
            wrap: true,
            columnGap: Length.px(10),
            rowGap: Length.px(4),
            minWidth: Length.zero,
          ),
        ],
        children: <Widget>[
          Checkbox(
            value: value == null,
            label: huiText('Automatic'),
            ariaLabel: '${edit.label}, ${huiText('Automatic')}',
            onChanged: edit.locked
                ? null
                : (bool on) => edit.refuse(on ? edit.clear() : edit.write(1)),
          ),
          if (value != null)
            NumberField(
              id: edit.id,
              label: edit.label,
              value: value,
              rule: _rule,
              unit: huiText('blocks'),
              locked: edit.locked,
              onRefused: edit.refuse,
              onWrite: (double? next) =>
                  next == null ? edit.clear() : edit.write(_rule.stored(next)),
            ),
        ],
      ),
    );
  }
}
