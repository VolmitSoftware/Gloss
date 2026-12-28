import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import '../support/test_link.dart';

const String _shop = 'menus/shop.json';
const String _chest = 'inventories/chest.json';
const String _sign = 'holograms/sign.json';
const String _hello = 'behaviors/hello.json';
const String _paid = 'behaviors/paid.json';

Json _says(String text, [Json more = const <String, Object?>{}]) =>
    <String, Object?>{'type': 'message', 'message': text, ...more};

Json _part(String id, Json data, [Json more = const <String, Object?>{}]) =>
    <String, Object?>{
      'id': id,
      'offset': const <num>[0, 0, 0],
      'data': data,
      ...more,
    };

Json _button(
  String id,
  List<Json> actions, [
  Json more = const <String, Object?>{},
]) => _part(id, <String, Object?>{
  'type': 'button',
  'icon': <String, Object?>{'type': 'text', 'text': id},
  'actions': actions,
}, more);

final TestDocuments _documents = <String, (WorkspaceDocKind, Json)>{
  'shop': (
    WorkspaceDocKind.menu,
    <String, Object?>{
      'offset': <num>[0, 1.7, 2.5],
      'vars': <String, Object?>{'tab': "'food'"},
      'components': <Json>[
        _button('greet', <Json>[
          _says('Hello {{ viewer.name }}', <String, Object?>{
            'trigger': 'left_click',
          }),
          _says('Rich', <String, Object?>{'when': 'viewer.level > 50'}),
          <String, Object?>{'type': 'delay', 'ticks': 20},
          _says('And later'),
        ]),
        _button('next', <Json>[
          <String, Object?>{
            'type': 'navigate',
            'mode': 'push',
            'target': 'other',
          },
        ]),
        _button('leave', <Json>[
          <String, Object?>{'type': 'close'},
        ]),
        _part('switch', <String, Object?>{
          'type': 'toggle',
          'condition': 'no',
          'expectedValue': 'yes',
          'trueActions': <Json>[_says('On')],
          'falseActions': <Json>[_says('Off')],
          'trueIcon': <String, Object?>{'type': 'text', 'text': 'on'},
          'falseIcon': <String, Object?>{'type': 'text', 'text': 'off'},
        }),
        _part('amount', <String, Object?>{
          'type': 'slider',
          'var': 'amount',
          'min': 0,
          'max': 10,
          'step': 2,
        }),
        _part('tabs', <String, Object?>{
          'type': 'tabs',
          'var': 'tab',
          'tabs': <Json>[
            <String, Object?>{'id': 'food', 'label': 'Food'},
            <String, Object?>{'id': 'tools', 'label': 'Tools'},
          ],
        }),
        _part('name', <String, Object?>{
          'type': 'field',
          'var': 'name',
          'label': 'Name',
        }),
        _part('goods', <String, Object?>{
          'type': 'list',
          'var': 'good',
          'source': "['pie', 'coffee']",
          'template': <String, Object?>{
            'type': 'button',
            'icon': <String, Object?>{'type': 'text', 'text': '{{ good }}'},
            'actions': <Json>[_says('One {{ good }}')],
          },
        }),
        _button('buy', <Json>[
          <String, Object?>{'type': 'setSession', 'var': 'tab', 'value': "'x'"},
          <String, Object?>{
            'type': 'emit',
            'name': 'paid',
            'args': <String, Object?>{'price': '{{ 2 + 3 }}'},
          },
        ]),
        _button(
          'rich',
          <Json>[_says('Hi')],
          <String, Object?>{'show': 'viewer.level > 50'},
        ),
        _part('title', <String, Object?>{
          'type': 'decoration',
          'icon': <String, Object?>{'type': 'text', 'text': 'Shop'},
        }),
        _button('much', <Json>[
          <String, Object?>{
            'type': 'repeat',
            'times': 1000,
            'steps': <Json>[_says('Again')],
          },
        ]),
        _button('ask', <Json>[
          <String, Object?>{
            'type': 'prompt',
            'kind': 'sign',
            'var': 'answer',
            'then': <Json>[_says('You wrote {{ input.value }}')],
          },
        ]),
        _button('costs', <Json>[
          <String, Object?>{
            'type': 'take',
            'item': <String, Object?>{'item': 'minecraft:diamond'},
            'amount': 1,
          },
          _says('Bought'),
        ]),
        _button('earn', <Json>[
          <String, Object?>{'type': 'addState', 'key': 'coins', 'value': '5'},
          <String, Object?>{'type': 'emit', 'name': 'earned'},
          _says('Now {{ state.coins }}'),
          <String, Object?>{'type': 'clearState', 'key': 'coins'},
        ]),
      ],
      'variants': <Json>[
        <String, Object?>{
          'id': 'night',
          'when': 'viewer.level > 50',
          'components': <Json>[
            _button('sleep', <Json>[_says('Zzz')]),
          ],
        },
      ],
    },
  ),
  'other': (
    WorkspaceDocKind.menu,
    <String, Object?>{
      'offset': <num>[0, 1.7, 2.5],
      'components': <Json>[_button('back', <Json>[])],
    },
  ),
  'chest': fixture(WorkspaceDocKind.inventory, <String, Object?>{
    'slots': <String, Object?>{
      '10': <String, Object?>{
        'type': 'button',
        'icon': <String, Object?>{'type': 'item', 'item': 'minecraft:stone'},
        'actions': <Json>[
          <String, Object?>{'type': 'call', 'action': 'thanks'},
        ],
      },
    },
    'actions': <String, Object?>{
      'thanks': <Json>[_says('Thanks {{ viewer.name }}')],
    },
  }),
  'sign': fixture(WorkspaceDocKind.hologram, <String, Object?>{
    'actions': <Json>[
      _says('Ouch', <String, Object?>{'trigger': 'left_click'}),
      _says('Hi', <String, Object?>{'trigger': 'right_click'}),
    ],
  }),
  'hello': (
    WorkspaceDocKind.behavior,
    <String, Object?>{
      'schemaVersion': 2,
      'revision': 1,
      'state': <String, Object?>{
        'visits': <String, Object?>{
          'scope': 'player',
          'type': 'number',
          'default': 0,
        },
      },
      'on': <Json>[
        <String, Object?>{
          'trigger': 'join',
          'when': 'state.visits < 3',
          'do': <Json>[
            <String, Object?>{
              'type': 'addState',
              'key': 'visits',
              'value': '1',
            },
            <String, Object?>{'type': 'delay', 'ticks': 40},
            _says('Visit {{ state.visits }}'),
          ],
        },
        <String, Object?>{
          'trigger': 'damage',
          'permission': 'example.hurt',
          'do': <Json>[_says('{{ args.amount }}')],
        },
        <String, Object?>{
          'trigger': 'interval',
          'everyTicks': 5,
          'do': <Json>[_says('Tick')],
        },
      ],
    },
  ),
  'paid': (
    WorkspaceDocKind.behavior,
    <String, Object?>{
      'schemaVersion': 2,
      'revision': 1,
      'state': <String, Object?>{
        'coins': <String, Object?>{
          'scope': 'player',
          'type': 'number',
          'default': 10,
        },
      },
      'on': <Json>[
        <String, Object?>{
          'trigger': 'emit',
          'name': 'earned',
          'do': <Json>[
            _says('Has {{ state.coins }}'),
            <String, Object?>{'type': 'addState', 'key': 'coins', 'value': '1'},
          ],
        },
        <String, Object?>{
          'trigger': 'emit',
          'name': 'paid',
          'do': <Json>[
            _says('Paid {{ args.price }}'),
            <String, Object?>{'type': 'delay', 'ticks': 10},
            _says('Come again'),
          ],
        },
        <String, Object?>{
          'trigger': 'inventory_click',
          'menu': 'chest',
          'do': <Json>[_says('Click on {{ args.component }}')],
        },
        <String, Object?>{
          'trigger': 'menu_open',
          'menu': 'other',
          'do': <Json>[_says('Opened')],
        },
      ],
    },
  ),
};

void main() {
  late ScreenDriver screen;
  setUp(() async => screen = await screenWith(_documents));

  Future<Json> play(
    String path,
    String at, [
    Json more = const <String, Object?>{},
  ]) => screen.call('play', <String, Object?>{'path': path, 'at': at, ...more});
  Future<String> refused(
    String path,
    String at, [
    Json more = const <String, Object?>{},
  ]) => screen.refusal('play', <String, Object?>{
    'path': path,
    'at': at,
    ...more,
  });

  /// `0 message Hello Builder`.
  List<String> told(Json answer) => <String>[
    for (final Json step in (answer['steps']! as List<Object?>).cast<Json>())
      <Object?>[
        step['tick'],
        step['type'],
        step['message'],
        step['starts'],
      ].nonNulls.join(' '),
  ];

  test('should name everything that can be pressed or started', () async {
    Future<Object?> places(String path) async =>
        (await screen.call('play', <String, Object?>{'path': path}))['places'];
    expect(await places(_shop), <String>[
      for (int i = 0; i < 15; i++)
        if (i != 10) '/components/$i',
      '/variants/0/components/0',
    ]);
    expect(await places(_chest), <String>[
      '/slots/10/actions',
      '/actions/thanks',
    ]);
    expect(await places(_sign), <String>['/actions']);
    expect(await places(_hello), <String>['/on/0', '/on/1', '/on/2']);
  });

  group('A press on a menu', () {
    test('should run its actions at their ticks', () async {
      final Json answer = await play(_shop, '/components/0');
      expect(told(answer), <String>[
        '0 message Hello Builder',
        '20 message And later',
      ]);
      expect(answer['menu'], _shop);
      expect(answer['values'], <String, Object?>{
        'session.tab': 'food',
        'state.coins': 10,
        'state.visits': 0,
      });
      expect(answer, isNot(contains('goesOn')));
    });

    test('should be made by the click and the player of the call', () async {
      expect(
        told(
          await play(_shop, '/components/0', <String, Object?>{
            'click': 'right_click',
            'sample': <String, Object?>{'name': 'Magda'},
          }),
        ),
        <String>['20 message And later'],
      );
      expect(screen.session.sample.name, 'Builder');
    });

    test('should stop to follow where the call says so', () async {
      final Json answer = await play(_shop, '/components/0', <String, Object?>{
        'ticks': 19,
      });
      expect(told(answer), <String>['0 message Hello Builder']);
      expect(answer['goesOn'], isTrue);
    });

    test('should say which menu is open afterwards', () async {
      final Json next = await play(_shop, '/components/1');
      expect(next['menu'], 'menus/other.json');
      expect(told(next), <String>[
        '0 navigate',
        '0 $_paid',
        '0 message Opened',
      ]);
      final Json closed = await play(_shop, '/components/2');
      expect(closed['closed'], isTrue);
      expect(closed, isNot(contains('menu')));
    });

    test('should know toggles, sliders, tabs, fields and lists', () async {
      final Json toggle = await play(_shop, '/components/3');
      expect(told(toggle), <String>['0 message On']);
      expect(toggle['runs'], 'trueActions');
      expect(
        told(await play(_shop, '/components/3/data/falseActions')),
        <String>['0 message Off'],
      );

      final Json slider = await play(_shop, '/components/4', <String, Object?>{
        'values': <String, Object?>{'session.amount': 4},
      });
      expect((slider['values']! as Json)['session.amount'], 6);
      final Json tabs = await play(_shop, '/components/5', <String, Object?>{
        'entry': 1,
      });
      expect(tabs['steps'], <Json>[
        <String, Object?>{
          'tick': 0,
          'sets': <String, Object?>{'session.tab': 'tools'},
        },
      ]);
      expect(told(await play(_shop, '/components/6')), <String>['0 prompt']);
      expect(
        told(await play(_shop, '/components/7', <String, Object?>{'entry': 1})),
        <String>['0 message One coffee'],
      );
      expect(
        await refused(_shop, '/components/7', <String, Object?>{'entry': 2}),
        '/components/7 has only 2 to press here.',
      );
    });

    test('should start the behaviors that hear of it', () async {
      final Json answer = await play(_shop, '/components/8');
      expect(told(answer), <String>[
        '0 setSession',
        '0 emit',
        '0 $_paid',
        '0 message Paid 5',
        '10 message Come again',
      ]);
      expect((answer['steps']! as List<Object?>).first, <String, Object?>{
        'tick': 0,
        'type': 'setSession',
        'var': 'tab',
        'value': "'x'",
        'sets': <String, Object?>{'session.tab': 'x'},
      });
    });

    test('should have one state with the behaviors', () async {
      final Json answer = await play(_shop, '/components/14');
      expect(told(answer), <String>[
        '0 addState',
        '0 emit',
        '0 $_paid',
        '0 message Has 15',
        '0 addState',
        '0 message Now 16',
        '0 clearState',
      ]);
      expect((answer['values']! as Json)['state.coins'], 10);
      expect(
        told(
          await play(_shop, '/components/14', <String, Object?>{
            'values': <String, Object?>{'state.coins': 1},
          }),
        ),
        contains('0 message Has 6'),
      );
    });

    test('should say why nothing happens', () async {
      const Json rich = <String, Object?>{
        'sample': <String, Object?>{'level': 60},
      };
      expect(
        (await play(_shop, '/components/9'))['nothing'],
        'This part does not show for this player.',
      );
      expect(
        (await play(_shop, '/components/9', rich))['nothing'],
        'This player gets the look night of the menu.',
      );
      expect(
        (await play(_shop, '/variants/0/components/0'))['nothing'],
        'This player gets the look Default of the menu.',
      );
      expect(
        told(await play(_shop, '/variants/0/components/0', rich)),
        <String>['0 message Zzz'],
      );
      expect(
        await refused(_shop, '/components/10'),
        '/components/10 takes no press.',
      );
    });

    test('should end what goes on for too long', () async {
      final Json answer = await play(_shop, '/components/11');
      expect(answer['steps'], hasLength(300));
      expect(answer['cut'], isTrue);
    });

    test('should go on with what the player answers', () async {
      expect(told(await play(_shop, '/components/12')), <String>['0 prompt']);
      expect(
        told(
          await play(
            _shop,
            '/components/12/data/actions/0/then',
            <String, Object?>{
              'values': <String, Object?>{'input.value': 'pie'},
            },
          ),
        ),
        <String>['0 message You wrote pie'],
      );
    });

    test('should end where the player has too little', () async {
      expect(told(await play(_shop, '/components/13')), <String>[
        '0 take',
        '0 message Bought',
      ]);
      expect(
        told(
          await play(_shop, '/components/13', <String, Object?>{
            'sample': <String, Object?>{
              'more': <String, Object?>{'isPoor': true},
            },
          }),
        ),
        <String>['0 take'],
      );
    });
  });

  test('should click a slot and a hologram', () async {
    expect(told(await play(_chest, '/slots/10')), <String>[
      '0 $_paid',
      '0 message Click on 10',
      '0 message Thanks Builder',
    ]);
    expect(told(await play(_sign, '/actions')), <String>['0 message Ouch']);
    expect(
      told(
        await play(_sign, '/actions', <String, Object?>{
          'click': 'right_click',
        }),
      ),
      <String>['0 message Hi'],
    );
    expect(
      (await play(_sign, '/actions/1'))['nothing'],
      'No action ran. Their clicks or conditions do not match.',
    );
  });

  group('A trigger', () {
    test('should run without the intervals beside it', () async {
      final Json answer = await play(_hello, '/on/0');
      expect(told(answer), <String>['0 addState', '40 message Visit 1']);
      expect(answer['values'], <String, Object?>{
        'state.coins': 10,
        'state.visits': 1,
      });
      expect(told(await play(_hello, '/on/2')), <String>['0 message Tick']);
    });

    test('should know what was before, and what came with it', () async {
      final Json third = await play(_hello, '/on/0', <String, Object?>{
        'values': <String, Object?>{'state.visits': 3},
      });
      expect(
        third['nothing'],
        'The condition of this entry does not hold for this player.',
      );
      expect(
        (await play(_hello, '/on/1'))['nothing'],
        'This player does not have the permission example.hurt.',
      );
      expect(
        told(
          await play(_hello, '/on/1', <String, Object?>{
            'values': <String, Object?>{'args.amount': 7},
            'sample': <String, Object?>{
              'permissions': <String>['example.hurt'],
            },
          }),
        ),
        <String>['0 message 7'],
      );
    });

    test('should run a part of its actions', () async {
      expect(told(await play(_hello, '/on/0/do/2')), <String>[
        '0 message Visit 0',
      ]);
      expect(told(await play(_hello, '/on/1/do')), hasLength(1));
    });
  });

  test('should refuse what it cannot play', () async {
    expect(
      await refused(_shop, '/offset'),
      startsWith('Nothing at /offset can be pressed or started.'),
    );
    expect(await refused(_shop, '/components/99'), isNotEmpty);
    expect(
      await refused(_hello, '/on/0', <String, Object?>{
        'values': <String, Object?>{'session.tab': 'x'},
      }),
      'Nothing reads session.tab here. Names begin with args. or state.',
    );
    expect(
      await refused(_shop, '/components/0', <String, Object?>{
        'values': <String, Object?>{
          'session.tab': <int>[1],
        },
      }),
      'values/session.tab is a text, a number, true or false.',
    );
  });

  test('should change nothing', () async {
    final String before = await screen.revision();
    final int sample = screen.session.sample.revision;
    await play(_shop, '/components/8');
    await play(_hello, '/on/0');
    expect(await screen.revision(), before);
    expect(screen.session.sample.revision, sample);
    expect(screen.session.open!.store.canUndo, isFalse);
  });
}
