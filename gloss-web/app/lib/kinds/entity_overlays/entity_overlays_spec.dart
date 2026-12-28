import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../logic/duration_value.dart' show HuiDurationUnit;
import '../../logic/entity_overlay_preview.dart' show entityOverlayVariables;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../hologram/own_looks.dart';
import '../nameplate/health_bar_rows.dart';
import 'entity_overlays_stage.dart';
import 'overlay_lines.dart';
import 'target.dart';

final class EntityOverlaysSpec extends KindSpec {
  const EntityOverlaysSpec();

  static const SampleText name = SampleText(
    'target-name',
    Words('Target name'),
    'Old Tom',
  );
  static const SampleNumber health = SampleNumber(
    'target-health',
    Words('Target health'),
    14,
    max: 2048,
    decimals: 1,
  );
  static const SampleNumber maxHealth = SampleNumber(
    'target-max-health',
    Words('Target max health'),
    20,
    min: 1,
    max: 2048,
    decimals: 1,
  );
  static const SampleNumber attack = SampleNumber(
    'attack',
    Words('Attack'),
    3,
    max: 2048,
    decimals: 1,
  );
  static const SampleNumber armor = SampleNumber(
    'armor',
    Words('Armor'),
    2,
    max: 1024,
    decimals: 1,
  );
  static const SampleSwitch react = SampleSwitch(
    'react',
    Words('React installed'),
  );
  static const SampleNumber stack = SampleNumber(
    'stack',
    Words('Stack size'),
    4,
    min: 1,
    within: react,
  );
  static const SampleSwitch adapt = SampleSwitch(
    'adapt',
    Words('Adapt installed'),
  );
  static const SampleSwitch insight = SampleSwitch(
    'insight',
    Words('Insight active'),
    within: adapt,
  );
  static const SampleSwitch exclusive = SampleSwitch(
    'exclusive',
    Words('Adapt exclusive'),
    within: adapt,
  );

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.entityOverlays;

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[
    targetRow,
    name,
    health,
    maxHealth,
    attack,
    armor,
    react,
    stack,
    adapt,
    insight,
    exclusive,
  ];

  static const List<RowSpec> _placement = <RowSpec>[
    NumberRow(
      JsonPath('verticalOffset'),
      Words('Vertical offset'),
      rule: NumberRule(min: -2, max: 8, step: .05),
      unit: Words('blocks'),
    ),
    NumberRow(
      JsonPath('healthSegments'),
      Words('Health segments'),
      rule: NumberRule(min: 1, max: 40, whole: true),
    ),
    healthBarRow,
  ];

  static final LookSpec _looks = LookSpec(
    defaults: JsonPath.document,
    sampleCondition: 'entity.healthPercent <= 25',
    page: PageSpec(<GroupSpec>[
      OverlayLines.group,
      const GroupSpec(
        id: 'health',
        label: Words('Health and placement'),
        rows: _placement,
      ),
      ...displayGroups.take(3),
    ]),
    follows: const <String>{'lines', 'health', 'display', 'box', 'particles'},
  );

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'health',
      label: Words('Health and placement'),
      open: true,
      rows: <RowSpec>[
        ..._placement,
        TimeRow(
          JsonPath('hitHighlightMs'),
          Words('Hit highlight'),
          unit: HuiDurationUnit.milliseconds,
          rule: NumberRule(min: 0, max: 10000, whole: true, step: 50),
        ),
      ],
    ),
    const GroupSpec(
      id: 'visibility',
      label: Words('Visibility'),
      open: true,
      rows: <RowSpec>[
        SwitchRow(JsonPath('enabled'), Words('Enabled'), fallback: true),
        ConditionRow(
          JsonPath('show'),
          Words('Pane visibility'),
          scope: entityOverlayVariables,
          advanced: true,
        ),
        SwitchRow(
          JsonPath('includePlayers'),
          Words('Include players'),
          fallback: true,
        ),
        SwitchRow(JsonPath('overrideNametag'), Words('Override mob nametags')),
        NumberRow(
          JsonPath('range'),
          Words('Display range'),
          rule: NumberRule(min: 1, max: 64),
          unit: Words('blocks'),
        ),
        NamesRow(
          JsonPath('blacklistWorlds'),
          Words('Excluded worlds'),
          catalog: Catalog.worlds,
        ),
        NamesRow(
          JsonPath('excludedEntityTypes'),
          Words('Excluded entity types'),
          catalog: Catalog.entities,
        ),
      ],
    ),
    const GroupSpec(
      id: 'limits',
      label: Words('Limits'),
      advanced: true,
      rows: <RowSpec>[
        TimeRow(
          JsonPath('updateIntervalTicks'),
          Words('Update interval'),
          rule: NumberRule(min: 1, max: 40, whole: true),
        ),
        NumberRow(
          JsonPath('maxEntitiesPerViewer'),
          Words('Maximum entities per viewer'),
          rule: NumberRule(min: 1, max: 256, whole: true),
        ),
        NumberRow(
          JsonPath('snapshotReadLimit'),
          Words('Snapshot read limit'),
          rule: NumberRule(min: 16, max: 65536, whole: true),
        ),
        NumberRow(
          JsonPath('maxActiveOverlays'),
          Words('Maximum active overlays'),
          rule: NumberRule(min: 16, max: 16384, whole: true),
        ),
      ],
    ),
    ...displayGroups.take(3),
    inheritanceGroup,
  ]);

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    OverlayLines.parts,
    otherLooks(_looks, advanced: true),
  ];

  @override
  Widget stage(PropertyContext context) => EntityOverlaysStage(context);
}
