import '../../logic/behavior_validation.dart' show behaviorTriggerOptions;
import '../../model/gloss_behavior.dart' show GlossBehaviorEntry;
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';

/// Everything that can start a behavior, in the words of the editor. What each
/// one accepts beside a condition stands in [behaviorTriggerOptions].
enum TriggerKind {
  join('join', Words('Join')),
  firstJoin('first_join', Words('First join')),
  quit('quit', Words('Leave')),
  respawn('respawn', Words('Respawn')),
  death('death', Words('Death'), args: <String>['cause']),
  kill('kill', Words('Kill')),
  damage('damage', Words('Damage'), args: <String>['amount', 'cause']),
  chat('chat', Words('Chat'), args: <String>['message']),
  command('command', Words('Command')),
  blockBreak('block_break', Words('Block broken'), args: <String>['block']),
  blockPlace('block_place', Words('Block placed'), args: <String>['block']),
  pickup(
    'pickup',
    Words('Item picked up'),
    args: <String>['material', 'amount'],
  ),
  drop('drop', Words('Item dropped'), args: <String>['material', 'amount']),
  worldChange(
    'world_change',
    Words('World changed'),
    args: <String>['from', 'to'],
  ),
  regionEnter(
    'region_enter',
    Words('Region entered'),
    args: <String>['region'],
  ),
  regionLeave('region_leave', Words('Region left'), args: <String>['region']),
  menuOpen('menu_open', Words('Menu opened'), args: <String>['menu']),
  menuClose('menu_close', Words('Menu closed'), args: <String>['menu']),
  menuClick(
    'menu_click',
    Words('Click in a menu'),
    args: <String>['menu', 'component'],
  ),
  inventoryClick(
    'inventory_click',
    Words('Click in an inventory'),
    args: <String>['menu', 'component'],
  ),
  interval('interval', Words('Interval')),
  serverStart('server_start', Words('Server start')),
  emit('emit', Words('Event'));

  const TriggerKind(this.key, this.label, {this.args = const <String>[]});

  final String key;
  final Words label;

  /// What its condition can read as `args.<name>`. A command and an event
  /// bring names of their own.
  final List<String> args;

  Set<String> get options => behaviorTriggerOptions[key]!;

  static const JsonPath path = JsonPath('trigger');

  /// Null for a name that this version of the server does not know.
  static TriggerKind? named(String name) {
    final String key = name.trim().toLowerCase();
    for (final TriggerKind kind in values) {
      if (kind.key == key) return kind;
    }
    return null;
  }

  static TriggerKind? of(PropertyContext entry) => named(entry.text(path));

  /// `Command /warp`: what starts [entry], and what it waits for.
  static String titleOf(GlossBehaviorEntry entry) {
    final TriggerKind? kind = named(entry.trigger);
    final String? waits = <String?>[
      if (kind == command && entry.name != null) '/${entry.name}',
      entry.name,
      entry.pattern,
      entry.material,
      entry.region,
      entry.component,
      entry.menu,
    ].nonNulls.where((String it) => it.isNotEmpty).firstOrNull;
    final String label = kind?.label.text ?? entry.trigger;
    return waits == null ? label : '$label $waits';
  }

  static final Set<String> _anyOption = <String>{
    for (final Set<String> options in behaviorTriggerOptions.values) ...options,
  };

  /// Gives an entry this trigger. The options that it does not accept go,
  /// because the server refuses the file with them; keys that nobody knows
  /// stay.
  Map<String, Object?> start(Map<String, Object?> entry) => <String, Object?>{
    for (final MapEntry<String, Object?> part in entry.entries)
      if (options.contains(part.key) || !_anyOption.contains(part.key))
        part.key: part.key == path.last ? key : part.value,
    if (this == interval && !entry.containsKey('everyTicks')) 'everyTicks': 20,
  };
}
