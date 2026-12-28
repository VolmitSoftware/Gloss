import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:gloss_editor/stage/hud/action_run.dart';
import 'package:gloss_editor/stage/hud/stage_event.dart';
import 'package:test/test.dart';

typedef _Action = Map<String, Object?>;

_Action _say(String text, {String? when, String? trigger, int? cooldown}) =>
    <String, Object?>{
      'type': 'message',
      'message': text,
      'when': ?when,
      'trigger': ?trigger,
      'cooldownTicks': ?cooldown,
    };

final class _Server {
  _Server({
    double chance = 0,
    Map<String, Object?>? named,
    bool Function(WorldEvent event, double tick)? onWorld,
  }) {
    run = ActionRun(
      scope: (Map<String, Object> more) =>
          GlossConditionContext(variables: <String, Object?>{...more}),
      texts: (Map<String, Object> more) =>
          GlossTextExpressionSamples(values: more),
      name: 'Steve',
      named: named ?? const <String, Object?>{},
      random: () => chance,
      onWorld: onWorld,
      answer: (StageEvent event, double tick) => said.add(switch (event) {
        MessageEvent(:final String text) => '$tick $text',
        NavigateEvent(:final String mode, :final String? target) =>
          '$tick $mode $target',
        CloseEvent() => '$tick close',
        _ => '$tick ${event.runtimeType}',
      }),
      ran: (_Action action, double tick) => ran.add(
        '$tick ${action['type']} '
        '${action['server'] ?? action['message'] ?? run.values}',
      ),
    );
  }

  late final ActionRun run;
  final List<String> said = <String>[], ran = <String>[];

  bool press(List<Object?> actions, {String? trigger, double tick = 0}) => run
      .start(actions, owner: 'a', trigger: trigger ?? 'left_click', tick: tick);
}

const _Action _place = <String, Object?>{
  'type': 'teleport',
  'world': 'minecraft:overworld',
  'x': 1,
  'y': 64,
  'z': 1,
  'yaw': 0,
  'pitch': 0,
};

void main() {
  test('a list runs to its end, unless an action stops it', () {
    final _Server server = _Server();
    expect(server.press(<Object?>[_say('one'), _say('two')]), isTrue);
    expect(
      server.press(<Object?>[
        <String, Object?>{'type': 'close'},
        _say('three'),
      ]),
      isFalse,
    );
    expect(server.said, <String>['0.0 one', '0.0 two', '0.0 close']);
  });

  test('it tells what ran, also when the player sees nothing of it', () {
    final _Server server = _Server();
    server.press(<Object?>[
      <String, Object?>{'type': 'setState', 'key': 'coins', 'value': '2 + 3'},
      <String, Object?>{
        'type': 'if',
        'when': 'state.coins > 9',
        'then': <Object?>[_say('rich')],
        'else': <Object?>[_say('{{state.coins}} coins')],
      },
      _say('never', when: 'false'),
      <String, Object?>{'type': 'connect', 'server': 'lobby'},
    ]);
    expect(server.ran, <String>[
      '0.0 setState {state.coins: 5.0}',
      '0.0 message 5 coins',
      '0.0 connect lobby',
    ]);
    expect(server.said, <String>['0.0 5 coins', '0.0 ConnectEvent']);
  });

  test('a trigger, a condition and a cooldown pass over one action', () {
    final _Server server = _Server();
    final List<Object?> actions = <Object?>[
      _say('right', trigger: 'right_click'),
      _say('never', when: '1 > 2'),
      _say('broken', when: '1 >'),
      _say('rests', cooldown: 20),
      _say('always'),
    ];
    server.press(actions);
    server.press(actions, tick: 19);
    server.press(actions, tick: 20);
    expect(server.said, <String>[
      '0.0 rests',
      '0.0 always',
      '19.0 always',
      '20.0 rests',
      '20.0 always',
    ]);
  });

  test('a delay lets the rest come later', () {
    final _Server server = _Server();
    expect(
      server.press(<Object?>[
        _say('now'),
        <String, Object?>{'type': 'delay', 'ticks': 10},
        _say('later'),
      ], tick: 5),
      isFalse,
    );
    server.run.reach(14.9);
    expect(server.said, <String>['5.0 now']);
    expect(server.run.waits, isTrue);
    server.run.reach(40);
    expect(server.said, <String>['5.0 now', '15.0 later']);
    expect(server.run.waits, isFalse);
  });

  test('a sequence keeps its cues, also behind a longer step', () {
    final _Server server = _Server();
    server.press(<Object?>[
      <String, Object?>{
        'type': 'sequence',
        'steps': <Object?>[
          <String, Object?>{'atTicks': 20, ..._say('second')},
          <String, Object?>{'atTicks': 5, ..._say('first')},
        ],
      },
      _say('after'),
    ]);
    server.run.reach(100);
    expect(server.said, <String>['5.0 first', '20.0 second', '20.0 after']);
  });

  group('a sequence', () {
    _Action scene({List<Object?>? steps, Map<String, Object?>? more}) =>
        <String, Object?>{
          'type': 'sequence',
          'steps':
              steps ??
              <Object?>[
                <String, Object?>{'atTicks': 10, ..._say('late')},
              ],
          ...?more,
        };

    test('ends where a player sneaks, when it lets him', () {
      const Map<String, Object?> skippable = <String, Object?>{
        'skippable': true,
      };
      final _Server server = _Server();
      server.press(<Object?>[
        scene(
          more: <String, Object?>{
            ...skippable,
            'onSkip': <Object?>[_say('skipped')],
          },
        ),
        _say('after'),
      ]);
      server.run
        ..reach(4)
        ..skip(4)
        ..reach(40);
      expect(server.said, <String>['4.0 skipped', '4.0 after']);

      server.said.clear();
      server.press(<Object?>[scene(), _say('after')], tick: 50);
      server.run
        ..skip(54)
        ..reach(90);
      expect(server.said, <String>['60.0 late', '60.0 after']);
    });

    test('goes with everything in it', () {
      final _Server server = _Server();
      server.press(<Object?>[
        scene(
          steps: <Object?>[
            scene(
              more: <String, Object?>{
                'skippable': true,
                'onSkip': <Object?>[_say('inner')],
              },
            ),
          ],
          more: <String, Object?>{
            'skippable': true,
            'onSkip': <Object?>[_say('outer')],
          },
        ),
      ]);
      server.run
        ..skip(1)
        ..skip(2)
        ..reach(40);
      expect(server.said, <String>['1.0 outer']);
    });

    test('runs one time, unless it was skipped', () {
      final _Action once = scene(
        more: <String, Object?>{'skippable': true, 'once': 'seen.intro'},
      );
      final _Server server = _Server();
      server.press(<Object?>[once]);
      server.run.skip(3);
      expect(server.run.values, isEmpty);
      server.press(<Object?>[once], tick: 20);
      server.run.reach(40);
      expect(server.run.values, <String, Object>{'state.seen.intro': true});
      server.press(<Object?>[once, _say('after')], tick: 50);
      server.run.reach(90);
      expect(server.said, <String>['30.0 late', '50.0 after']);
    });
  });

  test('a surface is only for whom its audience is', () {
    final _Server server = _Server();
    _Action send(Object when) => <String, Object?>{
      'type': 'surface',
      'surface': 'news',
      'audience': <String, Object?>{'when': when},
    };
    server.press(<Object?>[
      send('false'),
      send(false),
      send('1 < 2'),
      _say('after'),
    ]);
    expect(server.said, <String>['0.0 SurfaceEvent', '0.0 after']);
  });

  test('branches, repeats and parallel lists', () {
    final _Server server = _Server(chance: .3);
    server.press(<Object?>[
      <String, Object?>{
        'type': 'chance',
        'percent': 31,
        'then': <Object?>[_say('hit')],
        'else': <Object?>[_say('miss')],
      },
      <String, Object?>{
        'type': 'if',
        'when': 'false',
        'then': <Object?>[_say('yes')],
        'else': <Object?>[_say('no')],
      },
      <String, Object?>{
        'type': 'switch',
        'on': '1 + 1',
        'cases': <String, Object?>{
          '2': <Object?>[_say('two')],
        },
        'default': <Object?>[_say('other')],
      },
      <String, Object?>{
        'type': 'parallel',
        'branches': <Object?>[
          <Object?>[
            <String, Object?>{'type': 'delay', 'ticks': 3},
            _say('beside'),
          ],
        ],
      },
      <String, Object?>{
        'type': 'repeat',
        'times': 3,
        'everyTicks': 2,
        'steps': <Object?>[_say('again')],
      },
      _say('end'),
    ]);
    server.run.reach(100);
    expect(server.said, <String>[
      '0.0 hit',
      '0.0 no',
      '0.0 two',
      '0.0 again',
      '2.0 again',
      '3.0 beside',
      '4.0 again',
      // It waits after the last time as well.
      '6.0 end',
    ]);
  });

  test('a cooldown action has a key of its own', () {
    final _Server server = _Server();
    final List<Object?> actions = <Object?>[
      <String, Object?>{
        'type': 'cooldown',
        'key': 'kit',
        'ticks': 100,
        'then': <Object?>[_say('kit')],
        'else': <Object?>[
          _say('wait'),
          <String, Object?>{'type': 'stop'},
        ],
      },
      _say('done'),
    ];
    expect(server.press(actions), isTrue);
    expect(server.press(actions, tick: 50), isFalse);
    expect(server.said, <String>['0.0 kit', '0.0 done', '50.0 wait']);
  });

  test('what an action sets is known to the next', () {
    final _Server server = _Server(
      named: <String, Object?>{
        'greet': <Object?>[_say('%player% has {{ session.count }}')],
      },
    );
    server.press(<Object?>[
      <String, Object?>{'type': 'setSession', 'var': 'count', 'value': '2'},
      <String, Object?>{'type': 'call', 'action': 'greet'},
      <String, Object?>{'type': 'navigate', 'mode': 'page', 'target': 'next'},
    ]);
    expect(server.said, <String>['0.0 Steve has 2', '0.0 page next']);
  });

  group('what an action does in the world', () {
    test('reaches the world with its texts filled in', () {
      final List<WorldEvent> heard = <WorldEvent>[];
      final _Server server = _Server(
        onWorld: (WorldEvent event, double tick) {
          heard.add(event);
          return true;
        },
      );
      server.press(<Object?>[
        <String, Object?>{'type': 'setSession', 'var': 'n', 'value': '2 + 3'},
        <String, Object?>{
          'type': 'emit',
          'name': 'door',
          'args': <String, Object?>{
            'count': '{{ session.n }}',
            'who': '{{ "%player_name%" }}',
            'plain': 'n {{ session.n }}',
            'number': 7,
          },
        },
        <String, Object?>{
          'type': 'sky',
          'purpose': 'mood',
          'time': '{{ session.n }}000',
        },
        _say('after'),
      ]);
      expect(heard.map((WorldEvent event) => event.type), <String>[
        'emit',
        'sky',
      ]);
      expect(heard.first.action['args'], <String, Object?>{
        'count': 5.0,
        'who': '%player_name%',
        'plain': 'n {{ session.n }}',
        'number': 7,
      });
      expect(heard.last.action['time'], '5000');
      expect(server.said, <String>['0.0 after']);
    });

    test('is left out when something is missing', () {
      for (final _Action action in <_Action>[
        <String, Object?>{'type': 'emit'},
        <String, Object?>{'type': 'give', 'amount': '2'},
        <String, Object?>{'type': 'take'},
        <String, Object?>{'type': 'effect', 'effect': 'speed'},
        <String, Object?>{'type': 'particle'},
        <String, Object?>{'type': 'sky', 'purpose': 'mood'},
        <String, Object?>{'type': 'sky', 'time': '6000'},
        <String, Object?>{'type': 'camera', 'path': <Object?>[]},
        <String, Object?>{'type': 'glow', 'target': 'viewer'},
        <String, Object?>{'type': 'connect'},
        <String, Object?>{'type': 'connect', 'server': '-lobby'},
        <String, Object?>{'type': 'connect', 'server': 'a lobby'},
        <String, Object?>{..._place, 'world': 'world'},
        <String, Object?>{..._place, 'world': null},
        <String, Object?>{..._place, 'yaw': null},
        <String, Object?>{..._place, 'x': double.infinity},
      ]) {
        expect(StageEvent.ofAction(action), isNull, reason: '$action');
      }
    });

    test('ends the list when the player cannot pay', () {
      final _Server server = _Server(
        onWorld: (WorldEvent event, double tick) => event.type != 'take',
      );
      const _Action item = <String, Object?>{'type': 'item'};
      server.press(<Object?>[
        <String, Object?>{'type': 'give', 'item': item},
        _say('given'),
        <String, Object?>{'type': 'take', 'item': item},
        _say('taken'),
      ]);
      expect(server.said, <String>['0.0 given']);
    });

    test('a camera ends the list, but not a sequence', () {
      const _Action ride = <String, Object?>{
        'type': 'camera',
        'path': <Object?>[
          <String, Object?>{'x': 0, 'y': 64, 'z': 0},
        ],
      };
      final _Server server = _Server();
      server.press(<Object?>[ride, _say('never')]);
      server.press(<Object?>[
        <String, Object?>{
          'type': 'sequence',
          'steps': <Object?>[ride, _say('cue')],
        },
      ]);
      expect(server.said, <String>['0.0 cue']);
    });
  });
}
