import '../kinds/scoreboard/game_text.dart';
import '../logic/behavior_triggers.dart';
import '../logic/gloss_show.dart';
import '../logic/scoreboard_selection.dart' show GlossConditionContext;
import '../model/gloss_behavior.dart';
import '../session/editor_session.dart';
import '../stage/hud/action_run.dart';
import '../stage/hud/stage_event.dart';
import '../state/editor_store.dart';

typedef NamedBehavior = ({String id, GlossBehaviorDoc doc});

/// The behaviors of a workspace: which entries an event starts, and the lists
/// of actions that run (`BehaviorDispatcher`, `IntervalScheduler`).
///
/// ```dart
/// behaviors.fire(BehaviorEvent.kill('minecraft:pig'), playback.ticks);
/// behaviors.step(playback.ticks); // Once a tick.
/// ```
final class WorldBehaviors {
  WorldBehaviors({
    required this.session,
    required this.store,
    required this.documents,
    required this.answer,
    required this.onWorld,
    this.ran,
    this.did,
  });

  final EditorSession session;
  final EditorStore store;

  /// By their ids.
  final Iterable<NamedBehavior> Function() documents;
  final void Function(StageEvent event, double tick) answer;
  final bool Function(WorldEvent event, double tick) onWorld;

  /// Is told which entry of a behavior ran.
  final void Function(String id, int entry)? ran;

  /// Is told of every action, see [ActionRun.ran].
  final void Function(Map<String, Object?> action, double tick)? did;

  final Map<String, ActionRun> _runs = <String, ActionRun>{};

  /// `state.coins`, which all behaviors share.
  final Map<String, Object> state = <String, Object>{};
  int _depth = 0;
  static const int _deepest = 8;

  bool get waits => _runs.values.any((ActionRun run) => run.waits);

  /// Starts every entry that listens to [event]. Answers how many do.
  int fire(BehaviorEvent event, double tick) {
    int heard = 0;
    for (final NamedBehavior behavior in documents().toList()) {
      if (!behavior.doc.enabled) continue;
      for (final (int at, GlossBehaviorEntry entry)
          in behavior.doc.on.indexed) {
        if (!behaviorAccepts(entry, event, finds: _finds)) continue;
        heard++;
        run(behavior, at, event, tick);
      }
    }
    return heard;
  }

  /// Runs the entry [at] of [behavior] unless its permission or its condition
  /// keeps it from that. Answers whether it ran.
  bool run(NamedBehavior behavior, int at, BehaviorEvent event, double tick) {
    final GlossBehaviorEntry entry = behavior.doc.on[at];
    final String permission = entry.permission ?? '';
    if (permission.isNotEmpty &&
        !(event.hasViewer && session.sample.permissions.contains(permission))) {
      return false;
    }
    _declare(behavior.doc);
    if (!glossShowMatches(
      entry.when,
      scope: _person(<String, Object>{...state, ...event.values}),
      nowMs: (tick * 50).round(),
    )) {
      return false;
    }
    ran?.call(behavior.id, at);
    _runOf(behavior)
        .start(entry.actions, owner: 'on-$at', tick: tick, own: event.values);
    return true;
  }

  /// What every tick does: the intervals, and the lists that waited. [skips]
  /// is the tick at which the player begins to sneak.
  void step(int tick, {bool skips = false}) {
    for (final NamedBehavior behavior in documents().toList()) {
      if (!behavior.doc.enabled) continue;
      for (final (int at, GlossBehaviorEntry entry)
          in behavior.doc.on.indexed) {
        final int every = entry.everyTicks ?? 0;
        if (entry.trigger != 'interval' || every <= 0 || tick % every != 0) {
          continue;
        }
        run(
          behavior,
          at,
          BehaviorEvent('interval', hasViewer: entry.scope != 'global'),
          tick.toDouble(),
        );
      }
    }
    for (final ActionRun run in _runs.values.toList()) {
      if (skips) run.skip(tick.toDouble());
      if (run.waits) run.reach(tick.toDouble());
    }
  }

  /// Goes on after the player has answered what a behavior opened.
  ActionRun? get asked => _asked;
  ActionRun? _asked;

  void clear() {
    _runs.clear();
    state.clear();
    _asked = null;
  }

  // --- one behavior ------------------------------------------------------------------

  GlossConditionContext _person(Map<String, Object> more) =>
      session.sample.condition(
        more: <String, Object>{...GameText.knownOf(session, store), ...more},
      );

  ActionRun _runOf(NamedBehavior behavior) {
    final ActionRun run = _runs.putIfAbsent(behavior.id, () {
      late final ActionRun made;
      made = ActionRun(
        scope: (Map<String, Object> more) =>
            _person(<String, Object>{...more, ...state}),
        texts: (Map<String, Object> more) => GameText.samplesOf(
          session,
          store,
          more: <String, Object>{...more, ...state},
        ),
        name: session.sample.name,
        answer: (StageEvent event, double tick) {
          if (event is PromptEvent || event is DialogEvent) _asked = made;
          answer(event, tick);
        },
        onWorld: happens,
        ran: (Map<String, Object?> action, double tick) {
          _share(made, action);
          did?.call(action, tick);
        },
      );
      return made;
    });
    return run
      ..name = session.sample.name
      ..named = switch (behavior.doc.extras['actions']) {
        final Map<String, Object?> named => named,
        _ => const <String, Object?>{},
      }
      ..values.addAll(state);
  }

  /// What one list writes into the state, every other one reads.
  void _share(ActionRun by, Map<String, Object?> action) {
    if (!const <String>{
      'setState',
      'addState',
      'clearState',
    }.contains(action['type'])) {
      return;
    }
    final String key = 'state.${action['key']}';
    final Object? value = by.values[key] ?? _declared[key];
    if (value == null) {
      state.remove(key);
    } else {
      state[key] = value;
    }
    for (final ActionRun run in _runs.values) {
      if (value == null) {
        run.values.remove(key);
      } else {
        run.values[key] = value;
      }
    }
  }

  final Map<String, Object> _declared = <String, Object>{};

  void _declare(GlossBehaviorDoc doc) {
    for (final MapEntry<String, Object?> it in doc.state.entries) {
      final Object? first = switch (it.value) {
        {'default': final num value} => value.toDouble(),
        {'default': final Object value} => value,
        {'type': 'number'} => 0.0,
        {'type': 'boolean'} => false,
        {'type': 'string'} => '',
        _ => null,
      };
      if (first == null) continue;
      _declared['state.${it.key}'] = first;
      state.putIfAbsent('state.${it.key}', () => first);
    }
  }

  /// Does what an action asks of the world. An `emit` starts the entries that
  /// wait for it.
  bool happens(WorldEvent event, double tick) {
    if (event.type != 'emit') return onWorld(event, tick);
    if (_depth >= _deepest) return true;
    _depth++;
    fire(
      BehaviorEvent.emit('${event.action['name']}', <String, Object>{
        if (event.action['args'] case final Map<String, Object?> args)
          for (final MapEntry<String, Object?> arg in args.entries)
            arg.key: ?switch (arg.value) {
              final num number => number.toDouble(),
              final Object? other => other,
            },
      }),
      tick,
    );
    _depth--;
    return true;
  }

  /// The engine of the server only replaces, so a letter that nobody types
  /// says that it found something.
  bool _finds(String pattern, String text) =>
      '${session.host.filters.run(<String, Object?>{
            'filters': <Object?>[
              <String, Object?>{'match': pattern, 'replace': _mark},
            ],
            'filtering': <String, Object?>{'onLimit': 'keep-completed'},
          }, text)['message']}'
          .contains(_mark);

  static const String _mark = '\uE000';
}
