import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/parts_row.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'behavior_parts.dart';
import 'behavior_stage.dart';

const JsonPath _syntax = JsonPath('matching.syntax');

/// What the server does when something happens.
final class BehaviorSpec extends KindSpec {
  const BehaviorSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.behavior;

  @override
  Widget stage(PropertyContext context) => BehaviorStage(context);

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    const GroupSpec(
      id: 'behavior',
      label: Words('Behavior'),
      open: true,
      rows: <RowSpec>[
        SwitchRow(JsonPath('enabled'), Words('Enabled')),
        SwitchRow(
          JsonPath('allowServerCommands'),
          Words('Allow server commands'),
        ),
      ],
    ),
    partsOnPage(triggerGroup),
    partsOnPage(stateGroup),
    const GroupSpec(
      id: 'matching',
      label: Words('Chat matching'),
      advanced: true,
      rows: <RowSpec>[
        // Gloss knows one syntax, so the row is only there to put it right.
        TextRow(_syntax, Words('Syntax'), code: true, shownWhen: _isForeign),
        NumberRow(
          JsonPath('matching.maxInputCharacters'),
          Words('Maximum input characters'),
          rule: NumberRule(min: 1, max: 32768, whole: true),
        ),
        NumberRow(
          JsonPath('matching.maxPatternCharacters'),
          Words('Maximum pattern characters'),
          rule: NumberRule(min: 1, max: 4096, whole: true),
        ),
        NumberRow(
          JsonPath('matching.maxProgramSize'),
          Words('Maximum expression program size'),
          rule: NumberRule(min: 16, max: 1000000, whole: true),
        ),
        NumberRow(
          JsonPath('matching.maxNestingDepth'),
          Words('Maximum expression nesting'),
          rule: NumberRule(min: 1, max: 128, whole: true),
        ),
        NumberRow(
          JsonPath('matching.maxWorkUnits'),
          Words('Maximum search work units'),
          rule: NumberRule(min: 1, max: 100000000, whole: true),
        ),
      ],
    ),
    inheritanceGroup,
  ]);

  static bool _isForeign(PropertyContext behavior) =>
      behavior.isWritten(_syntax) && behavior.value(_syntax) != 're2';

  @override
  List<PartGroup> get parts => <PartGroup>[triggerGroup, stateGroup];
}
