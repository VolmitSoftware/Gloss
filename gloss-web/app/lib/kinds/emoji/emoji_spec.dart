import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'emoji_rows.dart';
import 'emoji_stage.dart';

final class EmojiSpec extends KindSpec {
  const EmojiSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.emoji;

  @override
  PageSpec get page => const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'emoji',
      label: Words('Emoji'),
      open: true,
      rows: <RowSpec>[
        GlyphRow(JsonPath('emoji'), Words('Glyph')),
        TextRow(JsonPath('trigger'), Words('Trigger'), code: true),
        SwitchRow(JsonPath('enabled'), Words('Enabled'), fallback: true),
      ],
    ),
    visibilityGroup,
    inheritanceGroup,
  ]);

  @override
  Widget stage(PropertyContext context) => EmojiStage(context);
}
