import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../../model/gloss_marker.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'marker_stage.dart';

final class MarkerSpec extends KindSpec {
  const MarkerSpec();

  /// What only a marker knows, in its label, its conditions and its scale.
  static const List<String> variables = <String>[
    'marker.id',
    'marker.x',
    'marker.y',
    'marker.z',
    'marker.distance',
  ];

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.marker;

  /// The [variables] of [marker], [distance] blocks away or as far as the
  /// sample says.
  static Map<String, Object> valuesOf(
    PropertyContext part,
    GlossMarkerDoc? marker, {
    double? distance,
  }) {
    return <String, Object>{
      'marker.id': part.workspace.workspace.active?.runtimeId ?? '',
      'marker.x': marker?.anchor.x ?? 0,
      'marker.y': marker?.anchor.y ?? 0,
      'marker.z': marker?.anchor.z ?? 0,
      'marker.distance': distance ?? part.session.sample.distance,
    };
  }

  @override
  GlossTextExpressionSamples textSamples(PropertyContext part) =>
      part.session.sample.texts(
        names: part.workspace.store.workspaceNames,
        more: valuesOf(part, part.workspace.store.markerDoc),
      );

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    _pin,
    const GroupSpec(
      id: 'icon',
      label: Words('Icon'),
      rows: <RowSpec>[IconRows(JsonPath('icon'), Words('Icon'))],
    ),
    const GroupSpec(
      id: 'position',
      label: Words('Position'),
      open: true,
      rows: <RowSpec>[AnchorRows(JsonPath('anchor'), Words('Position'))],
    ),
    _range,
    ...displayGroups.take(2),
    _edge,
    _trail,
    const GroupSpec(
      id: 'audience',
      label: Words('Audience'),
      rows: <RowSpec>[
        ConditionRow(
          JsonPath('audience.when'),
          Words('Viewer condition'),
          scope: variables,
        ),
      ],
    ),
    const GroupSpec(
      id: 'visibility',
      label: Words('Visibility'),
      advanced: true,
      rows: <RowSpec>[
        ConditionRow(
          JsonPath('show'),
          Words('Show condition'),
          scope: variables,
        ),
        TimeRow(JsonPath('lifetimeTicks'), Words('Lifetime')),
      ],
    ),
    inheritanceGroup,
  ]);

  static const GroupSpec _pin = GroupSpec(
    id: 'pin',
    label: Words('Pin'),
    open: true,
    rows: <RowSpec>[
      TextRow(JsonPath('label'), Words('Label'), preview: true),
      SwitchRow(JsonPath('waypoint'), Words('Locator bar')),
      // It colours the marker on the locator bar and nothing else.
      ColorRow(JsonPath('color'), Words('Color')),
      GroupRow(JsonPath('beam'), Words('Beam'), <RowSpec>[
        SwitchRow(JsonPath('beam.enabled'), Words('Enabled')),
        PickRow(
          JsonPath('beam.material'),
          Words('Material'),
          catalog: Catalog.blocks,
          // The state of a block may stand behind its name.
          free: true,
          placeholder: 'minecraft:white_stained_glass',
        ),
        NumberRow(
          JsonPath('beam.height'),
          Words('Height'),
          rule: NumberRule(min: 1, max: 384),
          fallback: 48,
          unit: Words('blocks'),
        ),
        NumberRow(
          JsonPath('beam.width'),
          Words('Width'),
          rule: NumberRule(min: .02, max: 8, step: .05),
          fallback: .25,
          unit: Words('blocks'),
        ),
        ColorRow(JsonPath('beam.glowColor'), Words('Glow color')),
      ]),
    ],
  );

  static const GroupSpec _range = GroupSpec(
    id: 'range',
    label: Words('Range'),
    open: true,
    rows: <RowSpec>[
      NumberRow(
        JsonPath('hideWithin'),
        Words('Hide within'),
        rule: NumberRule(min: 0, max: 1024),
        fallback: 0,
        unit: Words('blocks'),
      ),
      NumberRow(
        JsonPath('maxDistance'),
        Words('Max distance'),
        rule: NumberRule(min: 1, max: 4096),
        fallback: 256,
        unit: Words('blocks'),
      ),
      ExpressionRow(
        JsonPath('distanceScale'),
        Words('Distance scale'),
        result: ExpressionKind.number,
        scope: variables,
        onWrite: _writeScale,
      ),
    ],
  );

  /// The file has a text here, even for a plain number.
  static String? _writeScale(PropertyContext part, Object? value) =>
      part.document.write(
        part.root.join(const JsonPath('distanceScale')),
        '$value',
        step: 'change distance scale',
      );

  static const GroupSpec _edge = GroupSpec(
    id: 'edge',
    label: Words('Edge arrow'),
    advanced: true,
    rows: <RowSpec>[
      SwitchRow(JsonPath('edge.enabled'), Words('Enabled')),
      TextRow(JsonPath('edge.arrow'), Words('Arrow'), preview: true),
      SliderRow(
        JsonPath('edge.margin'),
        Words('Margin'),
        min: 0,
        max: 1,
        rule: NumberRule(min: 0, max: 1, step: .05),
      ),
    ],
  );

  static const GroupSpec _trail = GroupSpec(
    id: 'trail',
    label: Words('Trail'),
    advanced: true,
    rows: <RowSpec>[
      SwitchRow(JsonPath('trail.enabled'), Words('Enabled')),
      PickRow(
        JsonPath('trail.particle'),
        Words('Particle'),
        catalog: Catalog.particles,
        free: true,
        placeholder: 'minecraft:end_rod',
      ),
      ColorRow(JsonPath('trail.color'), Words('Color')),
      NumberRow(
        JsonPath('trail.spacing'),
        Words('Spacing'),
        rule: NumberRule(min: .25, max: 16, step: .25),
        fallback: 2,
        unit: Words('blocks'),
      ),
      NumberRow(
        JsonPath('trail.maxPoints'),
        Words('Maximum points'),
        rule: NumberRule(min: 1, max: 256, whole: true),
        fallback: 48,
      ),
    ],
  );

  @override
  Widget stage(PropertyContext context) => MarkerStage(context);
}
