import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'style_row.dart';
import 'waypoint_stage.dart';

final class WaypointSpec extends KindSpec {
  const WaypointSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.waypoint;

  @override
  Widget stage(PropertyContext context) => WaypointStage(context);

  @override
  List<SampleRow> get sampleRows => WaypointSample.rows;

  @override
  PageSpec get page => const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'position',
      label: Words('Position'),
      open: true,
      rows: <RowSpec>[AnchorRows(JsonPath('anchor'), Words('Position'))],
    ),
    GroupSpec(
      id: 'style',
      label: Words('Appearance'),
      open: true,
      rows: <RowSpec>[
        ColorRow(JsonPath('color'), Words('Color')),
        WaypointStyleRow(JsonPath('style'), Words('Style')),
        // What shows until the resource pack with the style has loaded.
        ChoiceRow(
          JsonPath('fallbackStyle'),
          Words('Fallback style'),
          options: WaypointStyleRow.shipped,
        ),
        NumberRow(
          JsonPath('range'),
          Words('Range'),
          rule: NumberRule(min: 0),
          unit: Words('blocks'),
        ),
      ],
    ),
    GroupSpec(
      id: 'audience',
      label: Words('Audience'),
      advanced: true,
      rows: <RowSpec>[
        ConditionRow(JsonPath('audience.when'), Words('Viewer condition')),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);
}
