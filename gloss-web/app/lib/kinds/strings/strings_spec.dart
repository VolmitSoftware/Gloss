import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'strings_stage.dart';

const JsonPath _entries = JsonPath('entries');

RowSpec _entry(JsonPath path) =>
    TextRow(path, null, preview: true, literal: true);

final class StringsSpec extends KindSpec {
  const StringsSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.strings;

  @override
  PageSpec get page => const PageSpec(<GroupSpec>[
    GroupSpec(
      id: 'language',
      label: Words('Language'),
      open: true,
      rows: <RowSpec>[
        TextRow(JsonPath('locale'), Words('Locale'), code: true),
        TextRow(JsonPath('fallback'), Words('Fallback'), code: true),
      ],
    ),
    GroupSpec(
      id: 'entries',
      label: Words('Entries'),
      open: true,
      count: _entries,
      rows: <RowSpec>[
        MapRows(
          _entries,
          Words('Entries'),
          names: MapNames.textKey,
          value: _entry,
        ),
      ],
    ),
    inheritanceGroup,
  ]);

  @override
  Widget stage(PropertyContext context) => StringsStage(context);
}
