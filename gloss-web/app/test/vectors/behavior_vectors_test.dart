/// What starts an entry of a behavior.
library;

import 'package:gloss_editor/logic/behavior_triggers.dart';
import 'package:gloss_editor/model/gloss_behavior.dart';
import 'package:test/test.dart';

import 'cases.dart';

Map<String, Object> _args(Object? raw) => <String, Object>{
  for (final MapEntry<String, Object?> arg in objectOf(raw).entries)
    arg.key: switch (arg.value) {
      final num number => number.toDouble(),
      final Object? other => other!,
    },
};

/// The patterns of the cases mean the same in Dart once their flag is taken
/// out.
bool _finds(String pattern, String text) {
  final bool ignoresCase = pattern.startsWith('(?i)');
  return RegExp(
    ignoresCase ? pattern.substring(4) : pattern,
    caseSensitive: !ignoresCase,
  ).hasMatch(text);
}

void main() {
  vectors('behavior-accepts', (VectorCase row) {
    final BehaviorEvent event = BehaviorEvent(
      row['trigger']! as String,
      args: _args(row['args']),
      selector: row['selector'] as String?,
      secondary: row['secondary'] as String?,
    );
    expect(
      behaviorAccepts(
        GlossBehaviorEntry.fromJson(row['entry']),
        event,
        finds: _finds,
      ),
      row['accepted'],
    );
    // What the page makes of the same things has to be the same event.
    final BehaviorEvent made = switch (event.trigger) {
      'chat' => BehaviorEvent.chat(event.selector!),
      'command' => BehaviorEvent.command(event.selector!, event.args),
      'emit' => BehaviorEvent.emit(event.selector!, event.args),
      'block_break' => BehaviorEvent.block(event.trigger, event.selector!),
      'pickup' || 'drop' => BehaviorEvent.item(
        event.trigger,
        event.selector!,
        whole(event.args['amount']),
      ),
      'region_enter' => BehaviorEvent.region(event.trigger, event.selector!),
      'menu_open' || 'menu_click' || 'inventory_click' => BehaviorEvent.menu(
        event.trigger,
        event.selector!,
        event.secondary,
      ),
      'kill' => BehaviorEvent.kill(event.selector!),
      'damage' => BehaviorEvent.damage(
        number(event.args['amount']),
        event.args['cause']! as String,
      ),
      'death' => BehaviorEvent.death(event.args['cause']! as String),
      'world_change' => BehaviorEvent.worldChange(
        event.args['from']! as String,
        event.args['to']! as String,
      ),
      _ => event,
    };
    expect(made.args, event.args);
    expect(made.selector, event.selector);
    expect(made.secondary, event.secondary);
  });

  vectors('behavior-arguments', (VectorCase row) {
    expect(behaviorArguments(row['raw']! as String), _args(row['parsed']));
  });
}
