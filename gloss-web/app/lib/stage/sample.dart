import '../logic/gloss_show.dart';
import '../logic/gloss_text.dart';
import '../logic/scoreboard_selection.dart';
import '../logic/server_names.dart';
import '../model/gloss_names.dart';
import '../property/specs.dart';
import '../state/notifier.dart';
import '../state/workspace.dart' show WorkspaceDocKind;

enum SampleGameMode {
  survival(Words('Survival')),
  creative(Words('Creative')),
  adventure(Words('Adventure')),
  spectator(Words('Spectator'));

  const SampleGameMode(this.label);

  final Words label;
}

/// The person that every stage is drawn for.
///
/// It is set once, in the bar of any stage, and holds for all of them until
/// the page closes. What only one kind needs is kept beside it, see [extra].
final class Sample extends ChangeNotifier {
  Sample();

  static const String defaultName = 'Builder';

  String _name = defaultName;
  Set<String> _groups = const <String>{'default'};
  Set<String> _permissions = const <String>{};

  /// What the documents asked for that were opened.
  Set<String> _asked = const <String>{};
  String _world = 'world';
  double _health = 18;
  double _maxHealth = 20;
  int _level = 27;
  int _ping = 42;
  SampleGameMode _gameMode = SampleGameMode.survival;
  int _time = 6000;
  double _distance = near;
  bool _sneaks = false;
  int _online = 86;
  int _maxOnline = 250;
  final Map<(WorkspaceDocKind, String), Object?> _extras =
      <(WorkspaceDocKind, String), Object?>{};
  int _revision = 0;

  /// Goes up with every change, for what a stage is drawn from.
  int get revision => _revision;

  String get name => _name;
  Set<String> get groups => _groups;
  Set<String> get permissions => _permissions;
  String get world => _world;
  double get health => _health;
  double get maxHealth => _maxHealth;
  int get level => _level;
  int get ping => _ping;
  SampleGameMode get gameMode => _gameMode;

  /// The time of day in ticks, 0 to 23999.
  int get time => _time;

  /// Blocks between the person and what a stage shows.
  double get distance => _distance;
  static const double near = 5;
  bool get isNear => _distance == near;
  bool get sneaks => _sneaks;
  int get online => _online;
  int get maxOnline => _maxOnline;

  set name(String value) => _put(value != _name, () => _name = value);
  set groups(Set<String> value) => _put(
    !_same(value, _groups),
    () => _groups = Set<String>.unmodifiable(value),
  );
  set permissions(Set<String> value) => _put(
    !_same(value, _permissions),
    () => _permissions = Set<String>.unmodifiable(value),
  );

  /// Lets the person begin with [permission], because the open document asks
  /// for it. Somebody who takes it away again keeps it away.
  void begin(String permission) {
    if (permission.isEmpty || _asked.contains(permission)) return;
    _asked = <String>{..._asked, permission};
    permissions = <String>{..._permissions, permission};
  }

  set world(String value) => _put(value != _world, () => _world = value);
  set maxHealth(double value) {
    final double next = value.clamp(1, 2048);
    _put(next != _maxHealth, () {
      _maxHealth = next;
      if (_health > next) _health = next;
    });
  }

  set health(double value) {
    final double next = value.clamp(0, _maxHealth);
    _put(next != _health, () => _health = next);
  }

  set level(int value) =>
      _put(value != _level, () => _level = value.clamp(0, 21863));
  set ping(int value) =>
      _put(value != _ping, () => _ping = value < 0 ? 0 : value);
  set gameMode(SampleGameMode value) =>
      _put(value != _gameMode, () => _gameMode = value);
  set time(int value) =>
      _put(value % 24000 != _time, () => _time = value % 24000);
  set distance(double value) {
    final double next = value.clamp(1, 160);
    _put(next != _distance, () => _distance = next);
  }

  set sneaks(bool value) => _put(value != _sneaks, () => _sneaks = value);
  set online(int value) =>
      _put(value != _online, () => _online = value < 0 ? 0 : value);
  set maxOnline(int value) =>
      _put(value != _maxOnline, () => _maxOnline = value < 0 ? 0 : value);

  bool inGroup(String group) => _groups.contains(group);
  bool hasPermission(String permission) => _permissions.contains(permission);

  // --- what only one kind needs -------------------------------------------------

  /// The value of [row] for [kind], as it is set or as it starts.
  T extra<T extends Object?>(WorkspaceDocKind kind, SampleRow row) =>
      (_extras[(kind, row.id)] ?? row.fallback) as T;

  void setExtra(WorkspaceDocKind kind, SampleRow row, Object? value) => _put(
    extra<Object?>(kind, row) != value,
    () => _extras[(kind, row.id)] = value,
  );

  bool get isDefault =>
      _extras.isEmpty &&
      _name == defaultName &&
      _same(_groups, const <String>{'default'}) &&
      _same(_permissions, _asked) &&
      _world == 'world' &&
      _health == 18 &&
      _maxHealth == 20 &&
      _level == 27 &&
      _ping == 42 &&
      _gameMode == SampleGameMode.survival &&
      _time == 6000 &&
      _distance == near &&
      !_sneaks &&
      _online == 86 &&
      _maxOnline == 250;

  void reset() => _put(!isDefault, () {
    _name = defaultName;
    _groups = const <String>{'default'};
    _permissions = _asked;
    _world = 'world';
    _health = 18;
    _maxHealth = 20;
    _level = 27;
    _ping = 42;
    _gameMode = SampleGameMode.survival;
    _time = 6000;
    _distance = near;
    _sneaks = false;
    _online = 86;
    _maxOnline = 250;
    _extras.clear();
  });

  // --- for the resolvers ----------------------------------------------------------

  /// The variables of expressions, by the names that Gloss gives them. The
  /// same person is viewer, subject and source.
  Map<String, Object> get variables {
    if (_variablesOf != _revision) {
      _variablesOf = _revision;
      final Map<String, Object> person = <String, Object>{
        ...serverPerson,
        'name': _name,
        'displayName': _name,
        'username': _name,
        'group': _groups.firstOrNull ?? '',
        'sneaking': _sneaks,
        'world': _world,
        'health': _health,
        'maxHealth': _maxHealth,
        'healthPercent': _health / _maxHealth * 100,
        'level': _level.toDouble(),
        'ping': _ping.toDouble(),
        'gameMode': _gameMode.name,
      };
      _variables = Map<String, Object>.unmodifiable(<String, Object>{
        ...glossScopedSampleValues,
        for (final String role in _roles)
          for (final MapEntry<String, Object> value in person.entries)
            '$role.${value.key}': value.value,
        for (final MapEntry<String, Object> value in serverWorld.entries)
          'world.${value.key}': value.value,
        'world.name': _world,
        'world.time': _time.toDouble(),
        'server.online': _online.toDouble(),
        'server.maxPlayers': _maxOnline.toDouble(),
      });
    }
    return _variables;
  }

  /// A condition also reads the names that a text gets from the catalog.
  Map<String, Object> get _known {
    if (_knownOf != _revision) {
      _knownOf = _revision;
      _knows = Map<String, Object>.unmodifiable(<String, Object>{
        ...glossServerNames.values,
        ...variables,
        for (final String role in _roles) ...<String, Object>{
          '$role.worldName': glossReadableName(_world),
          '$role.gameModeName': glossReadableName(_gameMode.name),
          '$role.groupName': glossReadableName(_groups.firstOrNull ?? ''),
        },
      });
    }
    return _knows;
  }

  int _knownOf = -1;
  Map<String, Object> _knows = const <String, Object>{};
  int _variablesOf = -1;
  Map<String, Object> _variables = const <String, Object>{};

  /// What the placeholders of other plugins answer.
  Map<String, Object> get placeholders => <String, Object>{
    'player_name': _name,
    'player_ping': _ping.toDouble(),
    'player_health': _health,
    'player_level': _level.toDouble(),
    'player_world': _world,
    'server_online': _online.toDouble(),
    'server_max_players': _maxOnline.toDouble(),
    'server_tps_1': 19.8,
  };

  /// For the texts of a stage, with the names catalog of the workspace.
  /// [more] are values that only this text knows.
  GlossTextExpressionSamples texts({
    GlossNamesCatalog names = const GlossNamesCatalog(),
    bool bedrock = false,
    Map<String, Object> more = const <String, Object>{},
  }) => GlossTextExpressionSamples(
    placeholders: placeholders,
    names: names,
    bedrockViewer: bedrock,
    values: more.isEmpty ? variables : <String, Object>{...variables, ...more},
  );

  /// What decides whether a condition holds. [more] are variables that only
  /// this kind knows.
  GlossConditionContext condition({
    Map<String, Object?> more = const <String, Object?>{},
  }) => GlossConditionContext(
    variables: more.isEmpty ? _known : <String, Object?>{..._known, ...more},
    permissions: _permissions,
    groups: _groups,
    permissionsByRole: _forEveryRole(_permissions),
    groupsByRole: _forEveryRole(_groups),
    placeholders: <String, String>{
      for (final MapEntry<String, Object> entry in placeholders.entries)
        entry.key: switch (entry.value) {
          final double number when number == number.roundToDouble() =>
            '${number.round()}',
          final Object value => '$value',
        },
    },
    metrics: const <String, double>{'react.tps': 19.8, 'react.tick-ms': 12.4},
  );

  static const List<String> _roles = <String>['viewer', 'subject', 'source'];

  static Map<String, Set<String>> _forEveryRole(Set<String> values) =>
      <String, Set<String>>{for (final String role in _roles) role: values};

  void _put(bool changed, void Function() write) {
    if (!changed) return;
    write();
    _revision++;
    notifyListeners();
  }

  static bool _same(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}
