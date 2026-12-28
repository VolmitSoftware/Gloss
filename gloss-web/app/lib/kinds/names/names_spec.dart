import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../model/gloss_names.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/value_rows.dart';
import 'names_stage.dart';

RowSpec _name(JsonPath path) =>
    TextRow(path, null, preview: true, literal: true);

/// The names that Gloss shows for what the game knows by an id.
final class NamesSpec extends KindSpec {
  const NamesSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.names;

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(<GroupSpec>[
    for (final GlossNameCategory category in GlossNameCategory.values)
      _group(category),
    inheritanceGroup,
  ]);

  @override
  Widget stage(PropertyContext context) => NamesStage(context);

  static GroupSpec _group(GlossNameCategory category) {
    final JsonPath path = JsonPath.document.key(category.name);
    final (Words label, MapNames names) = switch (category) {
      GlossNameCategory.materials => (
        const Words('Materials'),
        MapNames.material,
      ),
      GlossNameCategory.entities => (const Words('Entities'), MapNames.entity),
      GlossNameCategory.worlds => (const Words('Worlds'), MapNames.world),
      GlossNameCategory.gameModes => (
        const Words('Game modes'),
        MapNames.gameMode,
      ),
      GlossNameCategory.dimensions => (
        const Words('Dimensions'),
        MapNames.dimension,
      ),
      GlossNameCategory.damageCauses => (
        const Words('Damage causes'),
        MapNames.damageCause,
      ),
      GlossNameCategory.effects => (const Words('Effects'), MapNames.effect),
      GlossNameCategory.groups => (const Words('Groups'), MapNames.group),
    };
    return GroupSpec(
      id: category.name,
      label: label,
      open: true,
      count: path,
      rows: <RowSpec>[MapRows(path, label, names: names, value: _name)],
    );
  }
}
