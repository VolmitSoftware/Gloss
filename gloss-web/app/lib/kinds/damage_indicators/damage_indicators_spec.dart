import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData, Widget;

import '../../logic/damage_indicator_preview.dart';
import '../../logic/duration_value.dart' show HuiDurationUnit;
import '../../property/json_path.dart';
import '../../property/named_parts.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../entity_overlays/target.dart';
import '../entity_overlays/token_text_row.dart';
import '../hologram/own_looks.dart';
import 'damage_indicators_stage.dart';

final class DamageIndicatorsSpec extends KindSpec {
  const DamageIndicatorsSpec();

  static const SampleNumber amount = SampleNumber(
    'amount',
    Words('Amount'),
    7,
    max: 1024,
    decimals: 2,
  );
  static const SampleSwitch critical = SampleSwitch(
    'critical',
    Words('Critical hit'),
  );

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.damageIndicators;

  static Map<String, String> _tokens(PropertyContext part) => <String, String>{
    '{amount}': formatDamageIndicatorAmount(
      part.session.sample.extra<double>(
        WorkspaceDocKind.damageIndicators,
        amount,
      ),
      part.workspace.store.damageIndicatorsDoc?.limits.decimals ?? 0,
    ),
    ...sampleDamageNames,
  };

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[
    amount,
    critical,
    targetRow,
  ];

  @override
  PageSpec get page => _page;
  static const PageSpec _page = PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'limits',
      label: Words('Limits'),
      open: true,
      rows: <RowSpec>[
        TimeRow(
          JsonPath('limits.lifetimeMs'),
          Words('Lifetime'),
          unit: HuiDurationUnit.milliseconds,
          rule: NumberRule(min: 250, max: 30000, whole: true, step: 50),
        ),
        NumberRow(
          JsonPath('limits.minimumDelta'),
          Words('Minimum health change'),
          rule: NumberRule(min: 0, max: 1000, step: .001),
        ),
        NumberRow(
          JsonPath('limits.decimals'),
          Words('Decimal places'),
          rule: NumberRule(min: 0, max: 4, whole: true),
        ),
        NumberRow(
          JsonPath('limits.viewRange'),
          Words('View range'),
          rule: NumberRule(min: 4, max: 128),
          unit: Words('blocks'),
        ),
        NumberRow(
          JsonPath('limits.maxPerSecond'),
          Words('Maximum per second'),
          rule: NumberRule(min: 1, max: 1000, whole: true),
        ),
        TimeRow(
          JsonPath('limits.debounceMs'),
          Words('Shortest pause'),
          unit: HuiDurationUnit.milliseconds,
          rule: NumberRule(min: 0, max: 60000, whole: true, step: 50),
          advanced: true,
        ),
        TimeRow(
          JsonPath('limits.aggregationTicks'),
          Words('Aggregation ticks'),
          rule: NumberRule(min: 1, max: 200, whole: true),
          advanced: true,
        ),
        NumberRow(
          JsonPath('limits.maxPendingSamples'),
          Words('Maximum pending samples'),
          rule: NumberRule(min: 1, max: 16384, whole: true),
          advanced: true,
        ),
      ],
    ),
    audienceGroup,
    visibilityGroup,
    inheritanceGroup,
  ]);

  /// Who sees what the document draws.
  static const GroupSpec audienceGroup = GroupSpec(
    id: 'audience',
    label: Words('Audience'),
    rows: <RowSpec>[
      ConditionRow(JsonPath('audience.when'), Words('Viewer condition')),
    ],
  );

  static const LookSpec _looks = LookSpec(
    sampleCondition: 'event.amount >= 10',
    page: PageSpec(<GroupSpec>[
      GroupSpec(
        id: 'text',
        label: Words('Text'),
        open: true,
        rows: <RowSpec>[
          TokenTextRow(
            JsonPath('format'),
            Words('Text format'),
            tokens: <String, String>{'{amount}': '7', ...sampleDamageNames},
            now: _tokens,
          ),
        ],
      ),
      GroupSpec(
        id: 'path',
        label: Words('Path'),
        open: true,
        rows: <RowSpec>[
          VectorRow(
            JsonPath('offset'),
            Words('Spawn offset'),
            rule: NumberRule(min: -32, max: 32, step: .05),
          ),
          NumberRow(
            JsonPath('motion.horizontalSpeed'),
            Words('Horizontal speed'),
            rule: NumberRule(min: 0, max: 16, step: .05),
          ),
          NumberRow(
            JsonPath('motion.verticalSpeed'),
            Words('Vertical speed'),
            rule: NumberRule(min: -16, max: 16, step: .05),
          ),
          NumberRow(
            JsonPath('motion.verticalAcceleration'),
            Words('Vertical acceleration'),
            rule: NumberRule(min: -32, max: 32, step: .05),
          ),
          NumberRow(
            JsonPath('motion.spinDegreesPerSecond'),
            Words('Spin'),
            rule: NumberRule(min: -1440, max: 1440, step: 5),
          ),
        ],
      ),
      GroupSpec(
        id: 'size',
        label: Words('Size and fade'),
        open: true,
        rows: <RowSpec>[
          NumberRow(
            JsonPath('transform.startScale'),
            Words('Start scale'),
            rule: NumberRule(min: 0, max: 16, step: .05),
          ),
          NumberRow(
            JsonPath('transform.endScale'),
            Words('End scale'),
            rule: NumberRule(min: 0, max: 16, step: .05),
          ),
          SliderRow(
            JsonPath('transform.fadeStartFraction'),
            Words('Fade start'),
            min: 0,
            max: 1,
            rule: NumberRule(min: 0, max: 1, step: .01),
          ),
        ],
      ),
      ...displayGroups,
    ]),
  );

  /// The parts that the server draws with settings of their own.
  static const Map<String, Words> kinds = <String, Words>{
    'damage': Words('Damage'),
    'healing': Words('Healing'),
  };

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    namedParts(
      id: 'events',
      label: const Words('Events'),
      names: kinds,
      icons: const <String, IconData>{
        'damage': ArcaneIcon.heartCrack,
        'healing': ArcaneIcon.heartPlus,
      },
      page: (PropertyContext _) => _event,
      below: <PartGroup>[otherLooks(_looks)],
    ),
  ];

  static final PageSpec _event = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'event',
      label: Words('When'),
      open: true,
      rows: <RowSpec>[ConditionRow(JsonPath('when'), Words('Event condition'))],
    ),
    ...defaultGroups(_looks),
  ]);

  @override
  Widget stage(PropertyContext context) => DamageIndicatorsStage(context);
}
