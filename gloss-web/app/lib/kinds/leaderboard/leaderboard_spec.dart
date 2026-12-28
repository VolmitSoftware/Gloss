import 'package:arcane_ui/arcane_ui.dart' show Widget;

import '../../logic/gloss_text.dart' show GlossTextExpressionSamples;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/plain_rows.dart';
import '../../property/shared_groups.dart';
import '../../property/specs.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import '../../value/catalog.dart';
import '../../value/pick_row.dart';
import 'leaderboard_stage.dart';

/// A ranking, which scoreboards, holograms and menus read.
final class LeaderboardSpec extends KindSpec {
  const LeaderboardSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.leaderboard;

  @override
  PageSpec get page => _page;

  @override
  Widget stage(PropertyContext context) => LeaderboardStage(context);

  /// A row of the ranking knows who it is about and what they have.
  @override
  GlossTextExpressionSamples textSamples(PropertyContext part) =>
      part.session.sample.texts(
        names: part.workspace.store.workspaceNames,
        more: <String, Object>{'name': part.session.sample.name, 'value': 1250},
      );
}

const JsonPath _type = JsonPath('source.type');
const JsonPath _statistic = JsonPath('source.statistic');
const JsonPath _material = JsonPath('source.material');
const JsonPath _entity = JsonPath('source.entity');

/// The server reads the type in capitals as well, and `placeholder` for
/// `papi`.
String _typeOf(PropertyContext context) =>
    switch (context.text(_type).trim().toLowerCase()) {
      'papi' || 'placeholder' => 'papi',
      'metric' => 'metric',
      _ => 'statistic',
    };

bool _countsStatistic(PropertyContext context) =>
    _typeOf(context) == 'statistic';
bool _countsPlaceholder(PropertyContext context) => _typeOf(context) == 'papi';
bool _countsMetric(PropertyContext context) => _typeOf(context) == 'metric';

/// The statistics that the game counts for each block or item, and for each
/// kind of entity.
const Set<String> _perMaterial = <String>{
  'MINE_BLOCK',
  'USE_ITEM',
  'BREAK_ITEM',
  'CRAFT_ITEM',
  'PICKUP',
  'DROP',
};
const Set<String> _perEntity = <String>{'KILL_ENTITY', 'ENTITY_KILLED_BY'};

bool _isOneOf(PropertyContext context, Set<String> statistics) =>
    statistics.contains(context.text(_statistic).trim().toUpperCase());

bool _needsMaterial(PropertyContext context) =>
    _countsStatistic(context) &&
    (_isOneOf(context, _perMaterial) || context.isWritten(_material));

bool _needsEntity(PropertyContext context) =>
    _countsStatistic(context) &&
    (_isOneOf(context, _perEntity) || context.isWritten(_entity));

/// The server knows an entity by the name of its type, without a namespace.
String? _writeEntity(PropertyContext context, Object? value) =>
    context.document.write(
      context.root.join(_entity),
      '$value'.split(':').last.toUpperCase(),
      step: 'change entity',
    );

// Names out of the game and of PlaceholderAPI, in every language the same.
const String _statisticExample = 'PLAY_ONE_MINUTE';
const String _placeholderExample = '%player_level%';

const PageSpec _page = PageSpec(<GroupSpec>[
  GroupSpec(
    id: 'source',
    label: Words('Source'),
    open: true,
    rows: <RowSpec>[
      ChoiceRow(
        _type,
        Words('Counts'),
        anyCase: true,
        also: <String, String>{'placeholder': 'papi'},
        options: <Choice>[
          ('statistic', Words('Statistic')),
          ('papi', Words('Placeholder')),
          ('metric', Words('Metric')),
        ],
      ),
      TextRow(
        _statistic,
        Words('Statistic'),
        code: true,
        placeholder: Words(_statisticExample),
        shownWhen: _countsStatistic,
      ),
      PickRow(
        _material,
        Words('Material'),
        catalog: Catalog.materials,
        free: true,
        shownWhen: _needsMaterial,
      ),
      PickRow(
        _entity,
        Words('Entity'),
        catalog: Catalog.entities,
        free: true,
        shownWhen: _needsEntity,
        onWrite: _writeEntity,
      ),
      TextRow(
        JsonPath('source.placeholder'),
        Words('Placeholder'),
        code: true,
        placeholder: Words(_placeholderExample),
        shownWhen: _countsPlaceholder,
      ),
      TextRow(
        JsonPath('source.key'),
        Words('Metric key'),
        code: true,
        shownWhen: _countsMetric,
      ),
    ],
  ),
  GroupSpec(
    id: 'ranking',
    label: Words('Ranking'),
    open: true,
    rows: <RowSpec>[
      NumberRow(
        JsonPath('size'),
        Words('Rows'),
        rule: NumberRule(min: 1, max: 1000, whole: true),
      ),
      ChoiceRow(
        JsonPath('order'),
        Words('Order'),
        anyCase: true,
        also: <String, String>{'descending': 'desc', 'ascending': 'asc'},
        options: <Choice>[
          ('desc', Words('Highest first')),
          ('asc', Words('Lowest first')),
        ],
      ),
      ChoiceRow(
        JsonPath('reset'),
        Words('Resets'),
        anyCase: true,
        options: <Choice>[
          ('never', Words('Never')),
          ('hourly', Words('Hourly')),
          ('daily', Words('Daily')),
          ('weekly', Words('Weekly')),
          ('monthly', Words('Monthly')),
        ],
      ),
      SwitchRow(
        JsonPath('includeOffline'),
        Words('Include offline players'),
        fallback: true,
      ),
      NumberRow(
        JsonPath('sample.playersPerTick'),
        Words('Players per tick'),
        rule: NumberRule(min: 1, max: 64, whole: true),
        advanced: true,
      ),
    ],
  ),
  GroupSpec(
    id: 'format',
    label: Words('Row text'),
    open: true,
    rows: <RowSpec>[
      TextRow(JsonPath('format.value'), Words('Value'), preview: true),
      TextRow(JsonPath('format.name'), Words('Name'), preview: true),
    ],
  ),
  inheritanceGroup,
]);
