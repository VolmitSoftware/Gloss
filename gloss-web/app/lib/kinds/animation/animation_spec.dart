import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../logic/duration_value.dart' show HuiDurationUnit;
import '../../model/gloss_animation.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'animation_stage.dart';

const JsonPath _frames = JsonPath('frames');

final class AnimationSpec extends KindSpec {
  const AnimationSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.animation;

  @override
  PageSpec get page => const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'playback',
      label: Words('Playback'),
      open: true,
      rows: <RowSpec>[
        ChoiceRow(
          JsonPath('mode'),
          Words('Mode'),
          anyCase: true,
          options: <Choice>[
            ('ascend', Words('Ascend')),
            ('descend', Words('Descend')),
            ('ascend_descend', Words('Ping-pong')),
            ('random', Words('Random')),
          ],
        ),
        TimeRow(
          JsonPath('frameIntervalMs'),
          Words('Frame interval'),
          unit: HuiDurationUnit.milliseconds,
          rule: NumberRule(
            min: glossMinFrameIntervalMs * 1.0,
            max: glossMaxFrameIntervalMs * 1.0,
            step: 50,
            whole: true,
          ),
        ),
      ],
    ),
    GroupSpec(
      id: 'frames',
      label: Words('Frames'),
      open: true,
      count: _frames,
      rows: <RowSpec>[
        LinesRow(
          _frames,
          Words('Frames'),
          empty: Words('No frames'),
          entry: 'frame',
          add: Words('Add frame'),
        ),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  Widget stage(PropertyContext context) => AnimationStage(context);
}
