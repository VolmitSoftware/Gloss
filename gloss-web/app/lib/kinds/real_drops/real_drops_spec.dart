import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../model/gloss_real_drops.dart' show GlossRealDropScript;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/fold_row.dart';
import '../../value/value_rows.dart';
import '../damage_indicators/damage_indicators_spec.dart';
import '../entity_overlays/token_text_row.dart';
import '../hologram/own_looks.dart';
import 'profiles_spec.dart';
import 'real_drops_stage.dart';
import 'sample_drop.dart';
import 'script_rows.dart';

final class RealDropsSpec extends KindSpec {
  const RealDropsSpec();

  /// The item that is thrown. Without one the stage takes a block, a flat item
  /// and a thin block in turn.
  static const SampleText item = SampleText(
    'item',
    Words('Item'),
    '',
    placeholder: Words('In turn'),
  );

  /// A whole stack, so that every model of it shows.
  static const SampleNumber amount = SampleNumber(
    'amount',
    Words('Amount'),
    64,
    min: 1,
    max: 99,
  );
  static const SampleText customName = SampleText(
    'custom-name',
    Words('Custom name'),
    '',
  );
  static const SampleSwitch water = SampleSwitch('water', Words('In water'));

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.realDrops;

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[
    item,
    amount,
    customName,
    water,
  ];

  static final LookSpec _looks = LookSpec(
    sampleCondition: "drop.material == 'DIAMOND'",
    page: PageSpec(<GroupSpec>[
      _density,
      _size,
      _tumble,
      _landing,
      _labels,
      _filters,
      displayGroups[2],
      const GroupSpec(
        id: 'animation',
        label: Words('Animation'),
        rows: <RowSpec>[
          SwitchRow(
            JsonPath('animation.enabled'),
            Words('Run animation profiles'),
          ),
        ],
      ),
      _physics,
      _script,
    ]),
    below: Profiles.parts,
  );

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    ...defaultGroups(_looks),
    DamageIndicatorsSpec.audienceGroup,
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    otherLooks(_looks, advanced: true),
    ...Profiles.parts,
  ];

  @override
  Widget stage(PropertyContext context) => RealDropsStage(context);

  // --- the groups of a presentation -----------------------------------------------

  static const GroupSpec _density = GroupSpec(
    id: 'density',
    label: Words('Density'),
    open: true,
    rows: <RowSpec>[
      NumberRow(
        JsonPath('limits.maxVisualsPerStack'),
        Words('Models per stack'),
        rule: NumberRule(min: 1, max: 5, whole: true),
      ),
      NumberRow(
        JsonPath('limits.spread'),
        Words('Stack spread'),
        rule: NumberRule(min: 0, max: 1, step: .05),
      ),
      NumberRow(
        JsonPath('limits.maxVisualsPerChunk'),
        Words('Models per chunk'),
        rule: NumberRule(min: 8, max: 1024, whole: true),
      ),
      NumberRow(
        JsonPath('limits.viewRange'),
        Words('Model view range'),
        rule: NumberRule(min: 4, max: 128),
        unit: Words('blocks'),
      ),
      TimeRow(
        JsonPath('limits.updateIntervalTicks'),
        Words('Moving update interval'),
        rule: NumberRule(min: 1, max: 20, whole: true),
        advanced: true,
      ),
      TimeRow(
        JsonPath('limits.settledPollIntervalTicks'),
        Words('Settled poll interval'),
        rule: NumberRule(min: 2, max: 200, whole: true),
        advanced: true,
      ),
    ],
  );

  static const NumberRule _scale = NumberRule(min: .05, max: 2, step: .05);

  static const GroupSpec _size = GroupSpec(
    id: 'size',
    label: Words('Size'),
    open: true,
    rows: <RowSpec>[
      NumberRow(
        JsonPath('scale.defaultScale'),
        Words('Default items'),
        rule: _scale,
      ),
      NumberRow(JsonPath('scale.flatItems'), Words('Flat items'), rule: _scale),
      NumberRow(
        JsonPath('scale.thinBlocks'),
        Words('Thin blocks'),
        rule: _scale,
      ),
    ],
  );

  /// In degrees a second.
  static const NumberRule _turn = NumberRule(min: -1440, max: 1440, step: 5);

  static const GroupSpec _tumble = GroupSpec(
    id: 'tumble',
    label: Words('Tumble'),
    rows: <RowSpec>[
      SwitchRow(JsonPath('motion.tumble'), Words('Tumble while moving')),
      NumberRow(
        JsonPath('motion.speedMultiplier'),
        Words('Animation speed'),
        rule: NumberRule(min: .1, max: 4, step: .05),
      ),
      NumberRow(
        JsonPath('motion.degreesPerSecondX'),
        Words('X rotation'),
        rule: _turn,
      ),
      NumberRow(
        JsonPath('motion.degreesPerSecondY'),
        Words('Y rotation'),
        rule: _turn,
      ),
      NumberRow(
        JsonPath('motion.degreesPerSecondZ'),
        Words('Z rotation'),
        rule: _turn,
      ),
      SliderRow(
        JsonPath('motion.variance'),
        Words('Per-item variance'),
        min: 0,
        max: 1,
        rule: _share,
      ),
      SwitchRow(
        JsonPath('motion.changeOnBounce'),
        Words('Change tumble on bounce'),
      ),
      NumberRow(
        JsonPath('motion.velocityInfluence'),
        Words('Throw momentum'),
        rule: NumberRule(min: 0, max: 4, step: .05),
      ),
      SliderRow(
        JsonPath('motion.submergedSpinMultiplier'),
        Words('Submerged spin'),
        min: 0,
        max: 1,
        rule: _share,
      ),
      NumberRow(
        JsonPath('motion.groundRollMultiplier'),
        Words('Ground roll'),
        rule: NumberRule(min: 0, max: 4, step: .05),
      ),
    ],
  );

  static const NumberRule _share = NumberRule(min: 0, max: 1, step: .05);

  static const GroupSpec _landing = GroupSpec(
    id: 'landing',
    label: Words('Landing'),
    rows: <RowSpec>[
      ChoiceRow(
        JsonPath('landing.mode'),
        Words('Landing mode'),
        options: <Choice>[
          ('NATURAL', Words('Natural')),
          ('FLAT', Words('Flat')),
          ('UPRIGHT', Words('Upright')),
        ],
      ),
      NumberRow(
        JsonPath('landing.tiltDegrees'),
        Words('Natural face rotation'),
        rule: NumberRule(min: 0, max: 45),
      ),
      SwitchRow(JsonPath('landing.randomYaw'), Words('Random landing yaw')),
      TimeRow(
        JsonPath('landing.transitionTicks'),
        Words('Landing transition'),
        rule: NumberRule(min: 0, max: 20, whole: true),
      ),
      SliderRow(
        JsonPath('landing.faceAttraction'),
        Words('Resting face pull'),
        min: 0,
        max: 1,
        rule: _share,
      ),
      SliderRow(
        JsonPath('landing.movingFaceAttraction'),
        Words('Moving face pull'),
        min: 0,
        max: 1,
        rule: _share,
      ),
      NumberRow(
        JsonPath('landing.alignmentDegrees'),
        Words('Face snap tolerance'),
        rule: NumberRule(min: .05, max: 10, step: .05),
      ),
      TimeRow(
        JsonPath('landing.settleDelayTicks'),
        Words('Stable delay'),
        rule: NumberRule(min: 0, max: 100, whole: true),
      ),
    ],
  );

  static RowSpec _nameRow(JsonPath path) => TextRow(path, null, preview: true);

  static final GroupSpec _labels = GroupSpec(
    id: 'labels',
    label: const Words('Labels'),
    rows: <RowSpec>[
      const SwitchRow(JsonPath('labels.enabled'), Words('Enabled')),
      const TokenTextRow(
        JsonPath('labels.format'),
        Words('Format'),
        tokens: <String, String>{'{count}': '3', '{type}': 'Cobblestone'},
        now: dropLabelTokens,
      ),
      const NumberRow(
        JsonPath('labels.yOffset'),
        Words('Vertical offset'),
        rule: NumberRule(min: -4, max: 16, step: .05),
        unit: Words('blocks'),
      ),
      const SwitchRow(
        JsonPath('labels.useItemDisplayNames'),
        Words('Use item display names'),
      ),
      const MapRows(
        JsonPath('labels.names'),
        Words('Names'),
        names: MapNames.material,
        value: _nameRow,
      ),
      _bundle,
      FoldRow(
        const DisplayRows(JsonPath('labels.style'), Words('Display style')),
      ),
      FoldRow(const BoxRows(JsonPath('labels.box'), Words('Box decoration'))),
      const SwitchRow(
        JsonPath('labels.preserveCustomNames'),
        Words('Preserve custom names'),
        advanced: true,
      ),
      const ConditionRow(
        JsonPath('labels.show'),
        Words('Show condition'),
        advanced: true,
      ),
      FoldRow(
        const RefreshRows(JsonPath('labels.refresh'), Words('Display refresh')),
        advanced: true,
      ),
    ],
  );

  /// What stands over a bundle that has items in it.
  static const GroupRow _bundle = GroupRow(
    JsonPath('labels.bundle'),
    Words('Bundle'),
    <RowSpec>[
      SwitchRow(
        JsonPath('labels.bundle.vertical'),
        Words('One line per material'),
      ),
      TokenTextRow(
        JsonPath('labels.bundle.format'),
        Words('Single-line format'),
        tokens: <String, String>{
          '{total}': '12',
          '{contents}': '8x Dirt, 4x Torch',
        },
      ),
      TokenTextRow(
        JsonPath('labels.bundle.headerFormat'),
        Words('Header format'),
        tokens: <String, String>{'{total}': '12'},
      ),
      TokenTextRow(
        JsonPath('labels.bundle.entryFormat'),
        Words('Entry format'),
        tokens: <String, String>{'{count}': '8', '{type}': 'Dirt'},
      ),
      NumberRow(
        JsonPath('labels.bundle.entryLimit'),
        Words('Entry limit'),
        rule: NumberRule(min: 1, max: 10, whole: true),
      ),
      TokenTextRow(
        JsonPath('labels.bundle.moreFormat'),
        Words('More format'),
        tokens: <String, String>{'{remaining}': '2'},
      ),
    ],
  );

  static const GroupSpec _filters = GroupSpec(
    id: 'filters',
    label: Words('Filters'),
    rows: <RowSpec>[
      SwitchRow(
        JsonPath('filters.onlyPlayerDrops'),
        Words('Only player-thrown drops'),
      ),
      NamesRow(
        JsonPath('filters.disabledWorlds'),
        Words('Disabled worlds'),
        catalog: Catalog.worlds,
      ),
      NamesRow(
        JsonPath('filters.materialBlacklist'),
        Words('Material blacklist'),
        catalog: Catalog.materials,
      ),
    ],
  );

  static const GroupSpec _physics = GroupSpec(
    id: 'physics',
    label: Words('Physics'),
    advanced: true,
    rows: <RowSpec>[
      SwitchRow(JsonPath('physics.enabled'), Words('Move the item entity')),
      NumberRow(
        JsonPath('physics.gravityMultiplier'),
        Words('Gravity multiplier'),
        rule: NumberRule(min: 0, max: 4, step: .05),
      ),
      NumberRow(
        JsonPath('physics.bounce'),
        Words('Bounce'),
        rule: NumberRule(min: 0, max: .9, step: .05),
      ),
      NumberRow(
        JsonPath('physics.waterBuoyancy'),
        Words('Water buoyancy'),
        rule: _share,
      ),
      NumberRow(
        JsonPath('physics.waterDrag'),
        Words('Water drag'),
        rule: _share,
      ),
    ],
  );

  static final GroupSpec _script = GroupSpec(
    id: 'script',
    label: const Words('Script'),
    advanced: true,
    rows: <RowSpec>[
      const SwitchRow(JsonPath('script.enabled'), Words('Run the script')),
      const MapRows(
        JsonPath('script.vars'),
        Words('Variables'),
        names: MapNames.variable,
        value: ScriptRow.variable,
        limit: GlossRealDropScript.maxVars,
        ordered: true,
      ),
      _axes('offset', const Words('Offset'), '0'),
      _axes('rotation', const Words('Rotation'), '0'),
      _axes('scale', const Words('Scale'), '1'),
      const ScriptRow(
        JsonPath('script.glow'),
        Words('Glow'),
        neutral: "materialIs('torch') ? #FFAA55 : 0",
      ),
      const ScriptRow(
        JsonPath('script.visible'),
        Words('Visible'),
        neutral: 'true',
      ),
    ],
  );

  /// [neutral] changes nothing.
  static GroupRow _axes(String key, Words label, String neutral) => GroupRow(
    JsonPath('script.$key'),
    label,
    <RowSpec>[
      ScriptRow(JsonPath('script.$key.x'), const Words('X'), neutral: neutral),
      ScriptRow(JsonPath('script.$key.y'), const Words('Y'), neutral: neutral),
      ScriptRow(JsonPath('script.$key.z'), const Words('Z'), neutral: neutral),
    ],
  );
}
