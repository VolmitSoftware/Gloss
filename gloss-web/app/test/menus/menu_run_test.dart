/// A menu that a player has open: what the plugin does with his look, his
/// presses and his steps.
library;

import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/kinds/menu/menu_run.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/preview/menu_place.dart';
import 'package:gloss_editor/stage/hud/screens/screen_run.dart'
    show ScreenAnswer;
import 'package:gloss_editor/stage/hud/stage_event.dart';
import 'package:test/test.dart';

import 'menu_table.dart';
import 'menus_screen.dart';

Map<String, Object?> _says(String text, [Map<String, Object?>? more]) =>
    <String, Object?>{'type': 'message', 'message': text, ...?more};

Map<String, Object?> _to(String mode, [String? target]) => <String, Object?>{
  'type': 'navigate',
  'mode': mode,
  'target': ?target,
};

Map<String, Object?> _component(
  String id,
  Map<String, Object?> data, {
  double x = 0,
  double y = 0,
  Map<String, Object?> more = const <String, Object?>{},
}) => <String, Object?>{
  'id': id,
  'offset': <num>[x, y, 0],
  'data': data,
  ...more,
};

Map<String, Object?> _text(String text) => <String, Object?>{
  'type': 'text',
  'text': text,
};

String _messages(List<StageEvent>? events) => <String>[
  for (final StageEvent event in events ?? const <StageEvent>[])
    if (event is MessageEvent) event.text else '${event.runtimeType}',
].join(', ');

void main() {
  group('Where it hangs', () {
    test('it hangs before the feet of who opened it', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{'shop': threeButtons},
      );
      table.draw();
      expect(table.ids, <String>['one', 'two', 'three']);
      final Vector3 one = table.part('one').at;
      // Two blocks to his left, over the middle of the menu.
      expect(
        (one - const Vector3(-2, 2.7, -2.5)).length,
        lessThan(1e-6),
        reason: '$one',
      );
      expect(table.lines('one'), <String>['Press']);
    });

    test('it closes when he goes farther away than it allows', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(
            <Object?>[button('one', 0, 0)],
            <String, Object?>{'maxDistance': 5},
          ),
        },
      );
      table.draw();
      // Its own offset is free, so it allows a little more than five blocks.
      table.stands = (feet: const Vector3(0, 0, 3), yaw: 180);
      table.pass(1);
      expect(table.run.isOpen, isTrue);
      table.stands = (feet: const Vector3(0, 0, 9), yaw: 180);
      table.pass(1);
      expect(table.run.isOpen, isFalse);
      expect(table.run.end, MenuEnd.distance);
      expect(table.shot.things, isEmpty);
    });

    test('one that follows goes with his feet and his look', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(
            <Object?>[button('one', 0, 0)],
            <String, Object?>{'followPlayer': true},
          ),
        },
      );
      table.draw();
      table.stands = (feet: const Vector3(4, 0, 0), yaw: 0);
      table.pass(1);
      expect(
        (table.part('one').at - const Vector3(4, 1.7, 2.5)).length,
        lessThan(1e-6),
      );
    });

    test('a panel hangs where it is told to, however far he is', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{'shop': threeButtons},
        hangs: (HuiMenu menu) =>
            MenuPlace.of(menu.offset, const Vector3(200, 0, 0)),
      );
      table.draw();
      table.pass(2);
      expect(table.run.isOpen, isTrue);
      expect(
        (table.part('two').at - const Vector3(200, 1.7, -2.5)).length,
        lessThan(1e-6),
      );
    });
  });

  group('Hover', () {
    test('a button leans forward tick by tick, and back again', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            _component('go', <String, Object?>{
              'type': 'button',
              'highlightModifier': .4,
              'hoverDurationTicks': 4,
              'hoverEasing': 'linear',
              'icon': _text('Go'),
              'actions': <Object?>[],
            }),
          ]),
        },
      );
      table.draw();
      double out() => (table.run.shownAt('go')! - table.part('go').at).dot(
        table.part('go').plane.normal,
      );
      expect(out(), closeTo(0, 1e-9));
      final List<double> way = <double>[
        for (int i = 0; i < 5; i++)
          (() {
            table.pass(1, component: 'go');
            return out();
          })(),
      ];
      for (final (int at, double expected) in const <double>[
        .1,
        .2,
        .3,
        .4,
        .4,
      ].indexed) {
        expect(way[at], closeTo(expected, 1e-9));
      }
      expect(table.shot.moves, isFalse);
      table.pass(1);
      expect(out(), closeTo(.3, 1e-9));
      expect(table.shot.moves, isTrue);
      table.pass(3);
      expect(out(), closeTo(0, 1e-9));
      expect(table.shot.moves, isFalse);
    });

    test('everything on the look leans, the nearest one is pressed', () async {
      Map<String, Object?> at(String id, double z) => <String, Object?>{
        ...button(id, 0, 0, z: z, actions: <Object?>[_says(id)]),
      };
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[at('far', 1), at('near', 0)]),
        },
      );
      table.draw();
      table.pass(6, component: 'near');
      for (final String id in const <String>['far', 'near']) {
        expect(
          (table.run.shownAt(id)! - table.part(id).at).length,
          closeTo(.05, 1e-6),
          reason: id,
        );
      }
      expect(table.shot.over, 'near');
      expect(_messages(table.press('near')), 'near');
      expect(table.run.press(Ray3(table.eyes, Vector3.up)), isNull);
    });

    test('a clock that stands shows it at the end of its way', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{'shop': threeButtons},
      );
      table.draw();
      table.draw(component: 'two', plays: false);
      expect(
        (table.run.shownAt('two')! - table.part('two').at).length,
        closeTo(.05, 1e-6),
      );
    });

    test('its tooltip comes after its delay and goes at once', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            _component('go', <String, Object?>{
              'type': 'button',
              'icon': _text('Go'),
              'actions': <Object?>[],
              'tooltip': <String, Object?>{
                'lines': <String>['Costs {{ 2 + 3 }}', 'Gold'],
                'delayTicks': 3,
              },
            }),
          ]),
        },
      );
      table.draw();
      table.pass(2, component: 'go');
      expect(table.lines('go/tooltip'), isEmpty);
      expect(table.shot.moves, isTrue);
      table.pass(1, component: 'go');
      expect(table.lines('go/tooltip'), <String>['Costs 5', 'Gold']);
      final WorldText tip = table.written('go/tooltip/0')!;
      expect(tip.pressable, isFalse);
      // Over the icon and a little nearer to him.
      expect(tip.place.y, greaterThan(table.part('go').at.y));
      expect(tip.place.z, closeTo(table.part('go').at.z + .05, 1e-6));
      table.pass(1);
      expect(table.lines('go/tooltip'), isEmpty);
    });
  });

  group('Motion', () {
    test('without ticks it stands where the tick has it', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            _component(
              'go',
              <String, Object?>{'type': 'decoration', 'icon': _text('Go')},
              more: <String, Object?>{
                'motion': <String, Object?>{'x': 'time.ticks', 'ticks': 0},
              },
            ),
          ]),
        },
      );
      table.draw();
      expect(table.shot.moves, isTrue);
      table.pass(1);
      expect(table.run.shownAt('go')!.x, closeTo(1, 1e-6));
      table.draw(part: .5);
      expect(table.run.shownAt('go')!.x, closeTo(1, 1e-6));
    });

    test('with ticks the client goes after it', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            _component(
              'go',
              <String, Object?>{'type': 'decoration', 'icon': _text('Go')},
              more: <String, Object?>{
                'motion': <String, Object?>{
                  'x': 'time.ticks > 0 ? 4 : 0',
                  'ticks': 4,
                },
              },
            ),
          ]),
        },
      );
      table.draw();
      table.pass(1);
      expect(table.run.shownAt('go')!.x, closeTo(0, 1e-6));
      table.draw(part: .5);
      expect(table.run.shownAt('go')!.x, closeTo(.5, 1e-6));
      table.pass(1);
      expect(table.run.shownAt('go')!.x, closeTo(1, 1e-6));
    });
  });

  group('A press', () {
    test('runs what its trigger asks for', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            button(
              'buy',
              0,
              0,
              actions: <Object?>[
                _says('all'),
                _says('left', <String, Object?>{'trigger': 'left_click'}),
                _says('right', <String, Object?>{
                  'trigger': 'shift_right_click',
                }),
                <String, Object?>{'type': 'sound', 'sound': 'block.bell.use'},
              ],
            ),
          ]),
        },
      );
      table.draw();
      expect(_messages(table.press('buy')), 'all, left, SoundEvent');
      expect(
        _messages(table.press('buy', second: true, shift: true)),
        'all, right, SoundEvent',
      );
      expect(
        table.pressed.map((MenuPressed it) => '${it.id} ${it.trigger}'),
        <String>['buy left_click', 'buy shift_right_click'],
      );
      expect(table.ran, hasLength(6));
    });

    test('a toggle changes its side when its list ends', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(
            <Object?>[
              _component('lamp', <String, Object?>{
                'type': 'toggle',
                'condition': '{{ viewer.level > 5 }}',
                'expectedValue': 'true',
                'trueIcon': _text('On'),
                'falseIcon': _text('Off'),
                'trueActions': <Object?>[
                  _says('lit'),
                  <String, Object?>{
                    'type': 'if',
                    'when': 'session.stuck == 1',
                    'then': <Object?>[
                      <String, Object?>{'type': 'stop'},
                    ],
                  },
                ],
                'falseActions': <Object?>[_says('dark')],
              }),
              button(
                'stick',
                2,
                0,
                actions: <Object?>[
                  <String, Object?>{
                    'type': 'setSession',
                    'var': 'stuck',
                    'value': '1',
                  },
                ],
              ),
            ],
            <String, Object?>{
              'vars': <String, Object?>{'stuck': '0'},
            },
          ),
        },
      );
      table.draw();
      expect(table.lines('lamp'), <String>['On']);
      expect(_messages(table.press('lamp')), 'dark');
      table.pass(1);
      expect(table.lines('lamp'), <String>['Off']);
      expect(table.pressed.last.turnsOn, isFalse);
      expect(_messages(table.press('lamp')), 'lit');
      table.pass(1);
      expect(table.lines('lamp'), <String>['On']);
      table.press('lamp');
      table.press('stick');
      expect(_messages(table.press('lamp')), 'lit');
      table.pass(1);
      expect(table.lines('lamp'), <String>['Off']);
    });

    test('a slider goes by its step, and five of them with shift', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(
            <Object?>[
              _component('volume', <String, Object?>{
                'type': 'slider',
                'var': 'volume',
                'min': 0,
                'max': 100,
                'step': 10,
                'width': 2,
                'label': 'Volume {{ session.volume }}',
              }),
            ],
            <String, Object?>{
              'vars': <String, Object?>{'volume': '50'},
            },
          ),
        },
      );
      table.draw();
      expect(table.lines('volume'), <String>['Volume 50']);
      expect(table.press('volume'), isEmpty);
      // The label is read again after its ten ticks, like every text.
      table.pass(9);
      expect(table.lines('volume'), <String>['Volume 50']);
      expect(table.shot.moves, isTrue);
      table.pass(1);
      expect(table.lines('volume'), <String>['Volume 60']);
      expect(table.pass(1).moves, isFalse);
      table.press('volume', second: true, shift: true);
      table.pass(10);
      expect(table.lines('volume'), <String>['Volume 10']);
      expect(table.pressed.last.sets, ('volume', 10.0));
    });

    test('a field asks, and the answer lands in its variable', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(
            <Object?>[
              _component('name', <String, Object?>{
                'type': 'field',
                'var': 'name',
                'prompt': 'anvil',
                'label': 'Name: {{ session.name }}',
                'initial': 'Nobody',
              }),
            ],
            <String, Object?>{
              'vars': <String, Object?>{'name': "'Ann'"},
            },
          ),
        },
      );
      table.draw();
      final PromptEvent asks = table.press('name')!.single as PromptEvent;
      expect(asks.action['kind'], 'anvil');
      expect(asks.action['initial'], 'Ann');
      table.run.follow(
        const ScreenAnswer(null, <String, Object>{
          'input.value': 'Bob',
        }, variable: 'name'),
        1,
      );
      table.pass(10);
      expect(table.lines('name'), <String>['Name: Bob']);
    });

    test('a tab writes its id, and a look can follow it', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(
            <Object?>[
              _component('tabs', <String, Object?>{
                'type': 'tabs',
                'var': 'tab',
                'spacing': 2,
                'tabs': <Object?>[
                  <String, Object?>{'id': 'a', 'label': 'Armor'},
                  <String, Object?>{'id': 'b', 'label': 'Blocks'},
                ],
              }),
            ],
            <String, Object?>{
              'vars': <String, Object?>{'tab': "'a'"},
              'variants': <Object?>[
                <String, Object?>{
                  'id': 'blocks',
                  'priority': 1,
                  'when': "session.tab == 'b'",
                  'components': <Object?>[button('stone', 0, 0, text: 'Stone')],
                },
              ],
            },
          ),
        },
      );
      table.draw();
      expect(table.ids, <String>['tabs#0', 'tabs#1']);
      expect(table.run.look, isNull);
      table.press('tabs#1');
      table.pass(1);
      expect(table.run.look?.id, 'blocks');
      expect(table.ids, <String>['stone']);
    });

    test('an entry of a list knows what it stands for', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            _component('list', <String, Object?>{
              'type': 'list',
              'var': 'entry',
              'source': "['red', 'blue']",
              'template': <String, Object?>{
                'type': 'button',
                'icon': _text('{{ entry }}'),
                'actions': <Object?>[_says('You took {{ entry }}')],
              },
            }),
          ]),
        },
      );
      table.draw();
      expect(table.ids, <String>['list[0]', 'list[1]']);
      expect(_messages(table.press('list[1]')), 'You took blue');
    });

    test('what waits comes at its tick', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'shop': menuOf(<Object?>[
            button(
              'go',
              0,
              0,
              actions: <Object?>[
                _says('now'),
                <String, Object?>{'type': 'delay', 'ticks': 10},
                _says('later'),
              ],
            ),
          ]),
        },
      );
      table.draw();
      expect(_messages(table.press('go')), 'now');
      expect(table.pass(1).moves, isTrue);
      expect(table.run.reach(5), isEmpty);
      expect(_messages(table.run.reach(10)), 'later');
      expect(table.pass(1).moves, isFalse);
    });
  });

  group('Pages', () {
    test('push, back and home go through the menus', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'main': menuOf(<Object?>[
            button('on', 0, 0, actions: <Object?>[_to('push', 'shop')]),
            button('gone', 2, 0, actions: <Object?>[_to('push', 'nowhere')]),
          ]),
          'shop': menuOf(<Object?>[
            button('on', 0, 0, actions: <Object?>[_to('push', 'armor')]),
            button('home', 2, 0, actions: <Object?>[_to('home')]),
          ]),
          'armor': menuOf(<Object?>[
            button('back', 0, 0, actions: <Object?>[_to('back')]),
            button(
              'close',
              2,
              0,
              actions: <Object?>[
                <String, Object?>{'type': 'close'},
              ],
            ),
          ]),
        },
      );
      table.draw();
      table.press('gone');
      expect(table.run.id, 'main');
      table.press('on');
      expect(table.run.id, 'shop');
      table.pass(1);
      table.press('on');
      table.pass(1);
      expect(table.run.id, 'armor');
      table.press('back');
      table.pass(1);
      expect(table.run.id, 'shop');
      table.press('home');
      table.pass(1);
      expect(table.run.id, 'main');
      table.press('on');
      table.pass(1);
      table.press('on');
      table.pass(1);
      table.press('close');
      expect(table.run.isOpen, isFalse);
      expect(table.run.end, MenuEnd.action);
      expect(table.pass(1).things, isEmpty);
    });

    test('the next menu starts with its own values, state stays', () async {
      final MenuTable table = await MenuTable.open(
        <String, Map<String, Object?>>{
          'main': menuOf(<Object?>[
            button(
              'on',
              0,
              0,
              actions: <Object?>[
                <String, Object?>{
                  'type': 'setSession',
                  'var': 'n',
                  'value': '7',
                },
                <String, Object?>{
                  'type': 'setState',
                  'key': 'coins',
                  'value': '3',
                },
                _to('push', 'shop'),
              ],
            ),
          ]),
          'shop': menuOf(
            <Object?>[
              button('n', 0, 0, text: '{{ session.n }} {{ state.coins }}'),
            ],
            <String, Object?>{
              'vars': <String, Object?>{'n': '1'},
            },
          ),
        },
      );
      table.draw();
      table.press('on');
      table.pass(1);
      expect(table.lines('n'), <String>['1 3']);
    });
  });

  test('a menu whose condition is false is there and shows nothing', () async {
    final MenuTable table = await MenuTable.open(<String, Map<String, Object?>>{
      'shop': menuOf(
        <Object?>[button('one', 0, 0)],
        <String, Object?>{'show': 'viewer.level > 99'},
      ),
    });
    table.draw();
    expect(table.run.isOpen, isTrue);
    expect(table.shot.isHidden, isTrue);
    expect(table.shot.things, isEmpty);
  });

  test('another text stays open, other actions open it again', () async {
    final MenuTable table = await MenuTable.open(<String, Map<String, Object?>>{
      'shop': menuOf(<Object?>[
        _component('lamp', <String, Object?>{
          'type': 'toggle',
          'condition': '1',
          'expectedValue': '1',
          'trueIcon': _text('On'),
          'falseIcon': _text('Off'),
        }),
      ]),
    });
    int again = 0;
    table.run.onOpenedAgain = () => again++;
    table.draw();
    table.press('lamp');
    table.pass(1);
    expect(table.lines('lamp'), <String>['Off']);
    void change(void Function(Map<String, Object?> data) write) {
      final Map<String, Object?> json = table.menus['shop']!.toJson();
      write(
        ((json['components']! as List<Object?>).single!
                as Map<String, Object?>)['data']!
            as Map<String, Object?>,
      );
      table.menus['shop'] = MenuTable.read(json);
      table.document++;
      table.pass(1);
    }

    change((Map<String, Object?> data) => data['falseIcon'] = _text('Dark'));
    expect(table.lines('lamp'), <String>['Dark']);
    expect(again, 0);
    change(
      (Map<String, Object?> data) =>
          data['falseActions'] = <Object?>[_says('dark')],
    );
    expect(table.lines('lamp'), <String>['On']);
    expect(again, 1);
  });

  test('death and a teleport close it when the document says so', () async {
    for (final (String key, void Function(MenuRun run) happens, MenuEnd end)
        in <(String, void Function(MenuRun), MenuEnd)>[
          ('closeOnDeath', (MenuRun run) => run.died(), MenuEnd.death),
          (
            'closeOnTeleport',
            (MenuRun run) => run.teleported(),
            MenuEnd.teleport,
          ),
        ]) {
      for (final bool closes in const <bool>[true, false]) {
        final MenuTable table = await MenuTable.open(
          <String, Map<String, Object?>>{
            'shop': <String, Object?>{
              ...menuOf(<Object?>[button('one', 0, 0)]),
              key: closes,
            },
          },
        );
        table.draw();
        happens(table.run);
        expect(table.run.isOpen, !closes, reason: key);
        expect(table.run.end, closes ? end : null);
      }
    }
  });
}
