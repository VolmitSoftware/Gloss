import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../model/model.dart' show huiSoundSources;
import '../../property/add_button.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../action_rows.dart';
import '../entry_list.dart';
import '../inner_rows.dart';
import '../map_rows.dart';
import 'action_kinds.dart';
import 'action_list_view.dart';

/// The slider of the player's sound settings that a sound belongs to.
final class SoundCategoryRow extends RowSpec {
  const SoundCategoryRow()
    : super(const JsonPath('source'), const Words('Category'));

  /// The names that the game has for them.
  static String _nameOf(String source) => switch (source) {
    'master' => huiTextKey('sound_category.master', 'Master'),
    'music' => huiTextKey('sound_category.music', 'Music'),
    'record' => huiTextKey('sound_category.record', 'Records'),
    'weather' => huiTextKey('sound_category.weather', 'Weather'),
    'block' => huiTextKey('sound_category.block', 'Blocks'),
    'hostile' => huiTextKey('sound_category.hostile', 'Hostile creatures'),
    'neutral' => huiTextKey('sound_category.neutral', 'Neutral creatures'),
    'player' => huiTextKey('sound_category.player', 'Players'),
    'ambient' => huiTextKey('sound_category.ambient', 'Ambient environment'),
    'voice' => huiTextKey('sound_category.voice', 'Voice'),
    _ => huiText('{source} (not a known category)', <String, Object?>{
      'source': source,
    }),
  };

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final String value = context.text(path, 'master');
        return ArcaneSelect(
          id: edit.id,
          ariaLabel: edit.label,
          disabled: edit.locked,
          value: value,
          options: <ArcaneSelectOption>[
            for (final String source in <String>{...huiSoundSources, value})
              ArcaneSelectOption(label: _nameOf(source), value: source),
          ],
          onChanged: (String next) => edit.refuse(edit.write(next)),
        );
      });
}

/// Lists of actions that run beside each other.
final class BranchesRow extends RowSpec {
  const BranchesRow()
    : super(const JsonPath('branches'), const Words('Branches'));

  static const ActionRows _actions = ActionRows.inside(
    JsonPath.document,
    Words('Actions'),
  );

  @override
  Widget build(PropertyContext context) => WholeRow(
    context,
    this,
    EntryList(
      part: context,
      path: path,
      label: huiText('Branches'),
      entry: 'branch',
      empty: huiText('Nothing here yet'),
      look: (PropertyContext branch, int index) => EntryLook(
        huiText('Branch'),
        summary: _summary(branch.value(JsonPath.document)),
      ),
      body: (PropertyContext branch, int index, EntryTools tools) =>
          InnerActions(_actions, branch),
      add: (void Function(Object? value) add) =>
          AddButton(huiText('Add branch'), () => add(<Object?>[])),
    ),
  );

  static String _summary(Object? branch) => switch (branch) {
    final List<Object?> actions => <String>[
      for (final Object? action in actions)
        if (action is Map<String, Object?>)
          ActionKind.of(action['type'])?.label.text ?? '${action['type']}',
    ].join(', '),
    _ => '',
  };
}

/// Lists of actions by the value that runs them.
const MapRows casesRow = MapRows(
  JsonPath('cases'),
  Words('Cases'),
  names: MapNames.free,
  value: _caseActions,
  make: _noActions,
);

RowSpec _caseActions(JsonPath path) => ActionRows.inside(path, null);

Object? _noActions() => <Object?>[];
