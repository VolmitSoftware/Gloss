import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../logic/json_schema.dart';
import '../model/gloss_names.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/specs.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'catalog.dart';
import 'inner_rows.dart';
import 'map_entries.dart';
import 'name_source.dart';

/// What the names of a map stand for, for their check and their picker.
enum MapNames {
  free,
  symbol,
  material(Catalog.materials),
  entity(Catalog.entities),
  world(Catalog.worlds),
  gameMode(Catalog.gameModes),
  dimension(Catalog.dimensions),
  damageCause(Catalog.damageCauses),
  effect(Catalog.effects),
  group,
  textKey,
  variable,
  action,
  slot;

  const MapNames([this.catalog]);

  /// Where the names come from. Null for the ones that people make up.
  final Catalog? catalog;

  static final RegExp _variable = RegExp(r'^[A-Za-z0-9_]+$');
  static final RegExp _action = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// The names of the game stand in capitals in the drops, as the server lists
  /// them, and in small letters everywhere else.
  NameForm? formIn(WorkspaceDocKind kind) => switch (this) {
    material || entity =>
      kind == DocumentTypes.realDrops.kind ? NameForm.upper : NameForm.bare,
    _ => null,
  };

  /// How the file writes [typed].
  String write(String typed) => switch (this) {
    dimension => GlossNameCategory.dimensions.normalize(typed),
    group => GlossNameCategory.groups.normalize(typed),
    _ => typed.trim(),
  };

  /// What is wrong with a name that is not empty.
  String? check(String name) => switch (this) {
    variable when !_variable.hasMatch(name) => huiText(
      'Letters, digits and underscore only.',
    ),
    action when !_action.hasMatch(name) => huiText(
      'Letters, digits, dash and underscore, at most 64',
    ),
    symbol when name.runes.length != 1 => huiText('Use a single character.'),
    slot when int.tryParse(name) == null => huiText('Enter a whole number'),
    _ => null,
  };
}

/// A map with names that somebody chose. [value] is the row of one entry.
final class MapRows extends RowSpec {
  const MapRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    required this.names,
    required this.value,
    this.empty,
    this.make,
    this.limit,
    this.ordered = false,
  });

  final MapNames names;
  final RowSpec Function(JsonPath path) value;

  /// What shows when there are none.
  final Words? empty;

  /// What a new entry starts with, where the JSON model does not say it.
  final Object? Function()? make;

  /// How many the server takes.
  final int? limit;

  /// Whether an entry only knows the ones before it, so that somebody has to
  /// be able to move them.
  final bool ordered;

  /// Entries that change places are the same value, so their names count too.
  @override
  Object? watch(PropertyContext context) => switch (context.value(path)) {
    final Map<String, Object?> map when ordered => <Object?>[
      map,
      <Object?>[...map.keys],
    ],
    final Object? value => value,
  };

  Object? start(PropertyContext context, String name) => make != null
      ? make!()
      : switch (context.field(path.key(name))?.type) {
          GlossJsonType.object => <String, Object?>{},
          GlossJsonType.array => <Object?>[],
          _ => switch (names) {
            MapNames.variable => 0,
            MapNames.free ||
            MapNames.symbol ||
            MapNames.textKey ||
            MapNames.action ||
            MapNames.slot => '',
            // The name that Gloss shows without an entry.
            _ => glossReadableName(name),
          },
        };

  @override
  Widget build(PropertyContext context) =>
      WholeRow(context, this, MapEntries(this, context));
}
