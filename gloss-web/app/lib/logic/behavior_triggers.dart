/// Which entries of a behavior something starts, as `BehaviorDispatcher` and
/// `TriggerEvent` of the plugin decide it.
library;

import '../model/gloss_behavior.dart';

/// Something that happened to a player, or on the server.
final class BehaviorEvent {
  const BehaviorEvent(
    this.trigger, {
    this.args = const <String, Object>{},
    this.selector,
    this.secondary,
    this.hasViewer = true,
  });

  BehaviorEvent.damage(double amount, String cause)
    : this('damage', args: <String, Object>{'amount': amount, 'cause': cause});

  BehaviorEvent.death(String cause)
    : this('death', args: <String, Object>{'cause': cause});

  BehaviorEvent.kill(String creature) : this('kill', selector: creature);

  BehaviorEvent.chat(String message)
    : this(
        'chat',
        args: <String, Object>{'message': message},
        selector: message,
      );

  /// `block_break` or `block_place` of a block with its full id.
  BehaviorEvent.block(String trigger, String block)
    : this(trigger, args: <String, Object>{'block': block}, selector: block);

  /// `pickup` or `drop`.
  BehaviorEvent.item(String trigger, String material, int amount)
    : this(
        trigger,
        args: <String, Object>{
          'material': material,
          'amount': amount.toDouble(),
        },
        selector: material,
      );

  BehaviorEvent.worldChange(String from, String to)
    : this(
        'world_change',
        args: <String, Object>{'from': from, 'to': to},
        selector: to,
      );

  /// `region_enter` or `region_leave`.
  BehaviorEvent.region(String trigger, String region)
    : this(trigger, args: <String, Object>{'region': region}, selector: region);

  /// `menu_open`, `menu_close`, `menu_click` or `inventory_click`.
  BehaviorEvent.menu(String trigger, String menu, [String? component])
    : this(
        trigger,
        args: <String, Object>{'menu': menu, 'component': ?component},
        selector: menu,
        secondary: component,
      );

  BehaviorEvent.command(String name, Map<String, Object> args)
    : this('command', args: args, selector: name);

  BehaviorEvent.emit(String name, Map<String, Object> args)
    : this('emit', args: args, selector: name);

  /// What could have started [entry], with the words and names that it asks
  /// for. [world] is where that happens.
  factory BehaviorEvent.sampleOf(GlossBehaviorEntry entry, String world) =>
      switch (entry.trigger) {
        'damage' => BehaviorEvent.damage(3, 'entity_attack'),
        'death' => BehaviorEvent.death('entity_attack'),
        'kill' => BehaviorEvent.kill('minecraft:pig'),
        'chat' => BehaviorEvent.chat(entry.pattern ?? 'hello'),
        'command' => BehaviorEvent.command(
          entry.name ?? '',
          const <String, Object>{},
        ),
        'emit' => BehaviorEvent.emit(
          entry.name ?? '',
          const <String, Object>{},
        ),
        'block_break' || 'block_place' => BehaviorEvent.block(
          entry.trigger,
          _material(entry.material ?? 'stone'),
        ),
        'pickup' || 'drop' => BehaviorEvent.item(
          entry.trigger,
          _material(entry.material ?? 'diamond'),
          1,
        ),
        'world_change' => BehaviorEvent.worldChange(
          world == 'world' ? 'world_nether' : 'world',
          world,
        ),
        'region_enter' || 'region_leave' => BehaviorEvent.region(
          entry.trigger,
          entry.region ?? 'spawn',
        ),
        'menu_open' || 'menu_close' || 'menu_click' || 'inventory_click' =>
          BehaviorEvent.menu(entry.trigger, entry.menu ?? '', entry.component),
        'server_start' => const BehaviorEvent('server_start', hasViewer: false),
        _ => BehaviorEvent(entry.trigger, hasViewer: entry.scope != 'global'),
      };

  final String trigger;
  final Map<String, Object> args;

  /// What the option of the entry is compared with, and for a click the
  /// component.
  final String? selector, secondary;

  /// False for what happens to the server: an entry with a permission does not
  /// run then.
  final bool hasViewer;

  /// By the names that conditions and texts read.
  Map<String, Object> get values => <String, Object>{
    for (final MapEntry<String, Object> arg in args.entries)
      'args.${arg.key}': arg.value,
  };
}

/// Whether [event] starts [entry], before its permission and its condition.
/// [finds] says whether a pattern is found anywhere in a text.
bool behaviorAccepts(
  GlossBehaviorEntry entry,
  BehaviorEvent event, {
  required bool Function(String pattern, String text) finds,
}) {
  if (entry.trigger != event.trigger) return false;
  return switch (entry.trigger) {
    'region_enter' || 'region_leave' => _same(entry.region, event.selector),
    'block_break' || 'block_place' || 'pickup' || 'drop' =>
      entry.material == null ||
          _same(_material(entry.material!), event.selector),
    'chat' =>
      entry.pattern == null ||
          event.selector != null && finds(entry.pattern!, event.selector!),
    'command' || 'emit' => entry.name == event.selector,
    'menu_open' || 'menu_close' || 'menu_click' || 'inventory_click' =>
      (entry.menu == null || _same(entry.menu, event.selector)) &&
          (entry.component == null || _same(entry.component, event.secondary)),
    _ => true,
  };
}

bool _same(String? wanted, String? is_) =>
    wanted != null && wanted.toLowerCase() == is_?.toLowerCase();

String _material(String written) {
  final String key = written.trim().toLowerCase();
  return key.contains(':') ? key : 'minecraft:$key';
}

/// What stands behind the name of a command: `key=value` with numbers and
/// booleans, and a bare word for true (`TriggerEvent.parseArguments`).
Map<String, Object> behaviorArguments(String raw) => <String, Object>{
  for (final String token in raw.trim().split(RegExp(r'\s+')))
    if (token.isNotEmpty)
      if (token.indexOf('=') case final int equals when equals > 0)
        token.substring(0, equals): _typed(token.substring(equals + 1))
      else
        token: true,
};

Object _typed(String value) => switch (value.toLowerCase()) {
  'true' => true,
  'false' => false,
  _ => double.tryParse(value) ?? value,
};
