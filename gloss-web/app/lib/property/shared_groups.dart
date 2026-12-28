import '../value/value_rows.dart';
import 'json_path.dart';
import 'rows/plain_rows.dart';
import 'specs.dart';

/// Whether a document shows at all.
const GroupSpec visibilityGroup = GroupSpec(
  id: 'visibility',
  label: Words('Visibility'),
  rows: <RowSpec>[ConditionRow(JsonPath('show'), Words('Show condition'))],
);

/// Which document wins when several could show.
const GroupSpec selectionGroup = GroupSpec(
  id: 'selection',
  label: Words('Selection'),
  rows: <RowSpec>[
    ConditionRow(JsonPath('select.when'), Words('When')),
    NumberRow(
      JsonPath('select.priority'),
      Words('Priority'),
      rule: NumberRule(whole: true),
    ),
  ],
);

/// Who wears a nameplate or a nametag.
const GroupSpec assignmentGroup = GroupSpec(
  id: 'assignment',
  label: Words('Assignment'),
  open: true,
  rows: <RowSpec>[
    TextRow(
      JsonPath('select.permission'),
      Words('Required permission'),
      code: true,
    ),
    NumberRow(
      JsonPath('select.priority'),
      Words('Priority'),
      rule: NumberRule(whole: true, min: -1000, max: 1000),
    ),
    ConditionRow(JsonPath('select.when'), Words('Condition')),
  ],
);

/// What every text display in the world has.
const List<GroupSpec> displayGroups = <GroupSpec>[
  GroupSpec(
    id: 'display',
    label: Words('Display style'),
    rows: <RowSpec>[DisplayRows(JsonPath('style'), Words('Display style'))],
  ),
  GroupSpec(
    id: 'box',
    label: Words('Box decoration'),
    rows: <RowSpec>[BoxRows(JsonPath('box'), Words('Box decoration'))],
  ),
  GroupSpec(
    id: 'particles',
    label: Words('Particle layers'),
    count: JsonPath('particleLayers'),
    rows: <RowSpec>[
      ParticleRows(JsonPath('particleLayers'), Words('Particle layers')),
    ],
  ),
  GroupSpec(
    id: 'refresh',
    label: Words('Display refresh'),
    rows: <RowSpec>[RefreshRows(JsonPath('refresh'), Words('Display refresh'))],
  ),
];

/// The last group of every document page of a kind that has presets.
const GroupSpec inheritanceGroup = GroupSpec(
  id: 'inheritance',
  label: Words('Inheritance'),
  rows: <RowSpec>[PresetRow(JsonPath('preset'), Words('Preset'))],
);
