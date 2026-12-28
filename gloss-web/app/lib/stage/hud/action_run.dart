import 'dart:math' as math;

import '../../logic/gloss_show.dart';
import '../../logic/gloss_text.dart';
import '../../logic/preview_expr.dart';
import 'screens/screen_run.dart' show ScreenAnswer;
import 'stage_event.dart';

/// Runs the actions of a document in the order and at the ticks at which the
/// plugin's `ActionProgram` does, for what a player sees of them.
///
/// ```dart
/// final bool flips = run.start(actions, owner: 'slot-4', tick: clock.ticks);
/// run.reach(clock.ticks); // With every tick, for what waited.
/// ```
final class ActionRun {
  ActionRun({
    required this.scope,
    required this.texts,
    required this.name,
    required this.answer,
    this.onWorld,
    this.ran,
    this.named = const <String, Object?>{},
    double Function()? random,
  }) : _random = random ?? math.Random().nextDouble;

  /// The sample with more variables: those that an action has set.
  PExprScope Function(Map<String, Object> more) scope;
  GlossTextExpressionSamples Function(Map<String, Object> more) texts;

  /// Who does it.
  String name;

  /// The actions of the document that others call, by their name.
  Map<String, Object?> named;

  /// Is told what happens, at its tick.
  final void Function(StageEvent event, double tick) answer;

  /// Does what happens in the world, and says whether the list goes on: a
  /// `take` ends it when the player has not enough.
  final bool Function(WorldEvent event, double tick)? onWorld;

  /// Is told of every action that ran, with its texts filled in, also of one
  /// that shows nothing. What it has set is in [values] by then.
  final void Function(Map<String, Object?> action, double tick)? ran;
  final double Function() _random;

  /// What the actions have set: `session.tab`, `state.coins`.
  final Map<String, Object> values = <String, Object>{};
  final Map<String, double> _free = <String, double>{};
  final List<_Program> _waiting = <_Program>[];

  /// Whether something comes later.
  bool get waits => _waiting.isNotEmpty;

  /// Runs [actions]. Answers whether the list came to its end at once, which
  /// is when a toggle changes its side. [own] are values that only this list
  /// knows, such as the entry of a list that was pressed.
  bool start(
    Object? actions, {
    required String owner,
    String trigger = 'any',
    double tick = 0,
    Map<String, Object> own = const <String, Object>{},
  }) {
    final _Program program = _Program(trigger, tick, own);
    program.steps = _list(program, actions, owner).iterator;
    _go(program);
    return program.done && !program.stopped;
  }

  /// Goes on after the player has answered what the last list opened.
  void follow(ScreenAnswer answer, double tick) {
    if (answer.variable.isNotEmpty) {
      _set('session.${answer.variable}', answer.values['input.value']);
    }
    final _Program? asked = _asked;
    start(
      answer.actions,
      owner: 'then',
      trigger: asked?.trigger ?? 'any',
      tick: tick,
      own: <String, Object>{...?asked?.own, ...answer.values},
    );
  }

  /// The list that opened something last.
  _Program? _asked;

  /// Runs what waited for a tick until [tick].
  void reach(double tick) {
    while (true) {
      _Program? next;
      for (final _Program program in _waiting) {
        if (program.tick <= tick &&
            (next == null || program.tick < next.tick)) {
          next = program;
        }
      }
      if (next == null) return;
      _waiting.remove(next);
      _go(next);
    }
  }

  /// The player begins to sneak, which ends the sequences that let him.
  void skip(double tick) {
    for (final _Program program in _waiting.toList()) {
      if (program.scenes == 0) continue;
      _waiting.remove(program);
      program
        ..isSkipped = true
        ..tick = tick;
      _go(program);
    }
  }

  void clear() {
    _waiting.clear();
    _free.clear();
    values.clear();
  }

  void _go(_Program program) {
    if (program.steps.moveNext()) {
      program.tick += math.max(1, program.steps.current);
      _waiting.add(program);
    } else {
      program.done = true;
    }
  }

  // --- the list -------------------------------------------------------------------

  /// Every number is a wait in ticks. [_Program.stopped] ends all lists around.
  /// [cued] are the steps of a sequence.
  Iterable<int> _list(
    _Program program,
    Object? actions,
    String owner, {
    bool cued = false,
  }) sync* {
    if (actions is! List<Object?>) return;
    for (final (int index, Object? action) in actions.indexed) {
      if (action is! Map<String, Object?>) continue;
      if (!_open(program, action, '$owner/$index')) continue;
      yield* _action(program, action, '$owner/$index', cued: cued);
      if (program.stopped) return;
    }
  }

  bool _open(_Program program, Map<String, Object?> action, String key) {
    final Object trigger = action['trigger'] ?? 'any';
    if (trigger != 'any' && trigger != program.trigger) return false;
    final Object? when = action['when'];
    if (action['type'] != 'if' &&
        when is String &&
        when.trim().isNotEmpty &&
        !_holds(program, when)) {
      return false;
    }
    final int rest = _whole(action['cooldownTicks']) ?? 0;
    return rest <= 0 || _claim(key, rest, program.tick);
  }

  bool _claim(String key, int ticks, double now) {
    if ((_free[key] ?? now) > now) return false;
    _free[key] = now + ticks;
    return true;
  }

  Iterable<int> _action(
    _Program program,
    Map<String, Object?> action,
    String key, {
    required bool cued,
  }) sync* {
    switch (action['type']) {
      case 'stop':
        program.stopped = true;
      case 'delay':
        yield _whole(action['ticks']) ?? 1;
      case 'if':
        final Object? when = action['when'];
        final bool holds = when is String && _holds(program, when);
        yield* _list(program, action[holds ? 'then' : 'else'], key);
      case 'chance':
        final Object? percent = action['percent'];
        final bool hit = percent is num && _random() * 100 < percent;
        yield* _list(program, action[hit ? 'then' : 'else'], key);
      case 'cooldown':
        final bool free = _claim(
          'behavior:${action['key']}',
          _whole(action['ticks']) ?? 1,
          program.tick,
        );
        yield* _list(program, action[free ? 'then' : 'else'], key);
      case 'switch':
        final Object? cases = action['cases'];
        final Object? value = _value(program, action['on']);
        final String? name = value == null ? null : previewStringify(value);
        yield* _list(
          program,
          cases is Map<String, Object?> && cases.containsKey(name)
              ? cases[name]
              : action['default'],
          key,
        );
      case 'repeat':
        yield* _repeat(program, action, key);
      case 'sequence':
        yield* _sequence(program, action, key);
      case 'parallel':
        if (action['branches'] case final List<Object?> branches) {
          for (final (int at, Object? branch) in branches.indexed) {
            start(
              branch,
              owner: '$key/$at',
              trigger: program.trigger,
              tick: program.tick,
              own: program.own,
            );
          }
        }
      case 'call':
        yield* _list(program, named[action['action']], '${action['action']}');
      case 'setSession':
        _set('session.${action['var']}', _value(program, action['value']));
        _ran(program, action);
      case 'setState':
        _set('state.${action['key']}', _value(program, action['value']));
        _ran(program, action);
      case 'addState':
        final Object? before = values['state.${action['key']}'];
        final Object? more = _value(program, action['value']);
        if (more is double) {
          _set(
            'state.${action['key']}',
            (before is double ? before : 0.0) + more,
          );
        }
        _ran(program, action);
      case 'clearState':
        values.remove('state.${action['key']}');
        _ran(program, action);
      default:
        _tell(program, action, cued: cued);
    }
  }

  Iterable<int> _repeat(
    _Program program,
    Map<String, Object?> action,
    String key,
  ) sync* {
    final int times = _whole(action['times']) ?? 0;
    final int every = _whole(action['everyTicks']) ?? 0;
    final Object? condition = action['while'];
    for (int i = 0; i < math.min(times, 1024); i++) {
      if (condition is String && !_holds(program, condition)) return;
      yield* _list(program, action['steps'], key);
      if (program.stopped) return;
      if (every > 0) yield every;
    }
  }

  /// `SequenceMenuAction`. The state in `once` is only written at the end, not
  /// when the player skips it.
  Iterable<int> _sequence(
    _Program program,
    Map<String, Object?> action,
    String key,
  ) sync* {
    final Object? once = action['once'];
    if (once is String && values['state.$once'] == true) return;
    final int around = program.scenes;
    if (action['skippable'] == true) program.scenes++;
    for (final int wait in _steps(program, action, key)) {
      yield wait;
      if (!program.isSkipped || program.scenes == 0) continue;
      if (action['skippable'] != true) continue;
      program
        ..scenes = around
        ..isSkipped = false;
      yield* _list(program, action['onSkip'], key);
      return;
    }
    program.scenes = around;
    if (once is String && !program.stopped) _set('state.$once', true);
  }

  Iterable<int> _steps(
    _Program program,
    Map<String, Object?> action,
    String key,
  ) sync* {
    final List<({int cue, Object? action})> steps =
        <({int cue, Object? action})>[];
    if (action['steps'] case final List<Object?> written) {
      int before = 0;
      for (final Object? step in written) {
        if (step is! Map<String, Object?>) continue;
        before = _whole(step['atTicks']) ?? before;
        steps.add((cue: before, action: step));
      }
    }
    // Steps of one cue stay in the order in which they are written.
    final List<int> order = List<int>.generate(steps.length, (int at) => at)
      ..sort((int a, int b) {
        final int cue = steps[a].cue.compareTo(steps[b].cue);
        return cue != 0 ? cue : a.compareTo(b);
      });
    int elapsed = 0;
    for (final int at in order) {
      if (steps[at].cue > elapsed) {
        yield steps[at].cue - elapsed;
        elapsed = steps[at].cue;
      }
      yield* _list(
        program,
        <Object?>[steps[at].action],
        '$key/$at',
        cued: true,
      );
      if (program.stopped) return;
    }
  }

  /// These hand the player to something else, so nothing after them runs.
  static const Set<String> _last = <String>{
    'navigate',
    'close',
    'inventory',
    'prompt',
    'dialog',
  };

  void _tell(
    _Program program,
    Map<String, Object?> action, {
    required bool cued,
  }) {
    final StageEvent? event = StageEvent.ofAction(<String, Object?>{
      ..._ran(program, action),
      if (action['type'] == 'emit') 'args': _args(program, action['args']),
      // The chest gets them as they are written.
      if (action['type'] == 'inventory') 'args': action['args'],
    });
    // The plugin leaves out one that lacks something.
    if (event == null) return;
    if (event is WorldEvent) {
      final bool goesOn = onWorld?.call(event, program.tick) ?? true;
      // The ride of a camera has the player until it ends.
      if (!goesOn || event.type == 'camera' && !cued) program.stopped = true;
      return;
    }
    if (action['audience'] case {'when': final Object wanted}
        when !_shows(program, wanted)) {
      return;
    }
    if (event is PromptEvent || event is DialogEvent) _asked = program;
    answer(event, program.tick);
    if (_last.contains(action['type'])) program.stopped = true;
  }

  Map<String, Object?> _ran(_Program program, Map<String, Object?> action) {
    final Map<String, Object?> filled =
        _filled(program, action)! as Map<String, Object?>;
    ran?.call(filled, program.tick);
    return filled;
  }

  // --- values and texts --------------------------------------------------------------

  static int? _whole(Object? value) =>
      value is num && value.isFinite ? value.toInt() : null;

  Map<String, Object> _known(_Program program) => program.own.isEmpty
      ? values
      : <String, Object>{...values, ...program.own};

  bool _holds(_Program program, String condition) {
    try {
      return evalBool(
        parsePreviewExpr(condition),
        GlossShowScope(scope: scope(_known(program))),
      );
    } on PExprException {
      return false;
    }
  }

  bool _shows(_Program program, Object wanted) =>
      wanted is String ? _holds(program, wanted) : wanted == true;

  Object? _value(_Program program, Object? written) {
    if (written is! String) return written is num ? written.toDouble() : null;
    try {
      return evalPreviewExpr(
        parsePreviewExpr(written),
        GlossShowScope(scope: scope(_known(program))),
      );
    } on PExprException {
      return null;
    }
  }

  /// `EmitMenuAction`: an argument that is one expression keeps its type.
  Map<String, Object?> _args(_Program program, Object? written) =>
      <String, Object?>{
        if (written is Map<String, Object?>)
          for (final MapEntry<String, Object?> arg in written.entries)
            arg.key: switch (arg.value) {
              final String text when _wholeExpression(text) != null => _value(
                program,
                _wholeExpression(text),
              ),
              final Object? value => value,
            },
      };

  static String? _wholeExpression(String text) {
    final String trimmed = text.trim();
    return trimmed.startsWith('{{') && trimmed.endsWith('}}')
        ? trimmed.substring(2, trimmed.length - 2)
        : null;
  }

  void _set(String key, Object? value) {
    if (value != null) values[key] = value;
  }

  /// The lists in it run later, with the values of that moment.
  static const Set<String> _lists = <String>{
    'actions',
    'then',
    'unsupported',
    'onTimeout',
  };

  Object? _filled(_Program program, Object? node) => switch (node) {
    final Map<String, Object?> map => <String, Object?>{
      for (final MapEntry<String, Object?> entry in map.entries)
        entry.key: _lists.contains(entry.key)
            ? entry.value
            : _filled(program, entry.value),
    },
    final List<Object?> list => <Object?>[
      for (final Object? each in list) _filled(program, each),
    ],
    final String text => _text(program, text),
    _ => node,
  };

  String _text(_Program program, String text) {
    final String own = text
        .replaceAll('%player_name%', name)
        .replaceAll('%player%', name);
    return own.contains('{{')
        ? renderGlossLine(
            own,
            expressionSamples: texts(_known(program)),
          ).renderedText
        : own;
  }
}

final class _Program {
  _Program(this.trigger, this.tick, this.own);

  final String trigger;
  final Map<String, Object> own;

  /// Its own time, or the one at which it goes on.
  double tick;
  late final Iterator<int> steps;
  bool stopped = false, done = false;

  /// How many sequences that he can skip run in it, one in the other.
  int scenes = 0;
  bool isSkipped = false;
}
