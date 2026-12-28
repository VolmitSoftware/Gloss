import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../logic/duration_value.dart';
import '../../model/gloss_bubble_style.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart' show StoreNames;
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import '../scoreboard/game_rows.dart';
import 'bubble_motion_rows.dart';
import 'bubble_style_stage.dart';

final class BubbleStyleSpec extends KindSpec {
  const BubbleStyleSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.bubbleStyle;

  static const JsonPath _shimmer = JsonPath('shimmer');
  static const NumberRule _ms = NumberRule(
    min: 0,
    max: glossBubbleMaxShimmerOffsetMs * 1.0,
    step: 50,
    whole: true,
  );

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'text',
      label: Words('Text'),
      open: true,
      rows: <RowSpec>[
        TextRow(JsonPath('prefix'), Words('Prefix'), preview: true),
        TextRow(JsonPath('format'), Words('Format'), preview: true),
        VectorRow(
          JsonPath('offset'),
          Words('Offset'),
          standard: <num>[0, 0.3, 0],
        ),
      ],
    ),
    const GroupSpec(
      id: 'life',
      label: Words('Wrap and lifetime'),
      open: true,
      rows: <RowSpec>[
        NumberRow(
          JsonPath('wordWrapChars'),
          Words('Word wrap'),
          rule: NumberRule(
            min: glossBubbleMinWordWrapChars * 1.0,
            max: glossBubbleMaxWordWrapChars * 1.0,
            whole: true,
          ),
        ),
        TimeRow(
          JsonPath('maxAliveMs'),
          Words('Lifetime'),
          unit: HuiDurationUnit.milliseconds,
          rule: NumberRule(
            min: glossBubbleMinMaxAliveMs * 1.0,
            max: glossBubbleMaxMaxAliveMs * 1.0,
            step: 500,
            whole: true,
          ),
        ),
      ],
    ),
    const GroupSpec(
      id: 'stack',
      label: Words('Stack'),
      open: true,
      rows: <RowSpec>[
        NumberRow(
          JsonPath('stackDistance'),
          Words('Stack distance'),
          unit: Words('blocks'),
          rule: NumberRule(min: .05, max: 2, step: .01, decimals: 3),
        ),
        NumberRow(
          JsonPath('maxPerSender'),
          Words('Bubbles per sender'),
          rule: NumberRule(min: 1, max: 64, whole: true),
        ),
        ChoiceRow(
          JsonPath('overflow'),
          Words('Overflow'),
          anyCase: true,
          options: <Choice>[
            ('replace-oldest', Words('Replace oldest')),
            ('reject-new', Words('Reject new')),
          ],
        ),
      ],
    ),
    const GroupSpec(
      id: 'behavior',
      label: Words('Behavior'),
      rows: <RowSpec>[
        SwitchRow(JsonPath('followPlayer'), Words('Follow player')),
        SwitchRow(JsonPath('hideOwn'), Words('Hide own')),
        NamesRow(
          JsonPath('blacklistWorlds'),
          Words('Excluded worlds'),
          catalog: Catalog.worlds,
        ),
      ],
    ),
    GroupSpec(
      id: 'motion',
      label: const Words('Motion'),
      open: true,
      rows: bubbleMotionRows,
    ),
    const GroupSpec(
      id: 'shimmer',
      label: Words('Shimmer'),
      actions: <GroupAction>[
        GroupAction(
          Words('Original Gloss'),
          ArcaneIcon.rotateCcw,
          _originalShimmer,
        ),
      ],
      rows: <RowSpec>[
        SwitchRow(JsonPath('shimmer.spawn'), Words('At spawn')),
        SwitchRow(JsonPath('shimmer.flyAway'), Words('At fly-away')),
        ColorRow(JsonPath('shimmer.color'), Words('Band color')),
        NumberRow(
          JsonPath('shimmer.width'),
          Words('Band width'),
          rule: NumberRule(
            min: glossBubbleMinShimmerWidth * 1.0,
            max: glossBubbleMaxShimmerWidth * 1.0,
            whole: true,
          ),
        ),
        TimeRow(
          JsonPath('shimmer.durationMs'),
          Words('Sweep duration'),
          unit: HuiDurationUnit.milliseconds,
          rule: NumberRule(
            min: glossBubbleMinShimmerDurationMs * 1.0,
            max: glossBubbleMaxShimmerDurationMs * 1.0,
            step: 50,
            whole: true,
          ),
        ),
        TimeRow(
          JsonPath('shimmer.spawnDelayMs'),
          Words('Spawn delay'),
          unit: HuiDurationUnit.milliseconds,
          rule: _ms,
          shownWhen: _atSpawn,
        ),
        TimeRow(
          JsonPath('shimmer.flyAwayLeadMs'),
          Words('Fly-away lead'),
          unit: HuiDurationUnit.milliseconds,
          rule: _ms,
          shownWhen: _atFlyAway,
        ),
      ],
    ),
    ...displayGroups.take(3),
    // Without a rule a player gets the style by choice only, so whether there
    // is one is a setting of its own.
    const GroupSpec(
      id: 'selection',
      label: Words('Selection'),
      base: JsonPath('select'),
      rows: <RowSpec>[
        BlockRow(Words('Select rule'), <String, Object?>{
          'when': "viewer.world == 'world'",
          'priority': 0,
        }),
        ConditionRow(
          JsonPath('when'),
          Words('When'),
          shownWhen: BlockRow.isThere,
        ),
        NumberRow(
          JsonPath('priority'),
          Words('Priority'),
          rule: NumberRule(whole: true),
          advanced: true,
          shownWhen: BlockRow.isThere,
        ),
      ],
    ),
    displayGroups[3],
    visibilityGroup,
    inheritanceGroup,
    GroupSpec(
      id: 'server',
      label: const Words('On the server'),
      rows: <RowSpec>[
        FactRow(
          const Words('Permission'),
          (PropertyContext context) =>
              '$glossBubbleStylePermissionPrefix'
              '${context.workspace.store.menuId}',
        ),
      ],
    ),
  ]);

  static bool _atSpawn(PropertyContext context) =>
      context.advanced ||
      context.flag(const JsonPath('shimmer.spawn'), fallback: true);

  static bool _atFlyAway(PropertyContext context) =>
      context.advanced ||
      context.flag(const JsonPath('shimmer.flyAway'), fallback: true);

  static void _originalShimmer(PropertyContext context) {
    final String? refused = context.document.write(
      _shimmer,
      GlossBubbleShimmer().toJson(),
      step: 'change shimmer',
    );
    if (refused != null) context.session.messages.problem(refused);
  }

  @override
  Widget stage(PropertyContext context) => BubbleStyleStage(context);
}
