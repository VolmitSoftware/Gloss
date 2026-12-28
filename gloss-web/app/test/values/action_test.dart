import 'package:arcane_ui/workbench.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/editor_store.dart' show EditorView;
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const String _list = 'components[0].data.actions';

Future<ScreenDriver> _open(
  List<Object?> actions, {
  ActionScope scope = ActionScope.menu,
  EditorMode mode = EditorMode.advanced,
}) => openRows(
  WorkspaceDocKind.menu,
  <RowSpec>[
    ActionRows(const JsonPath(_list), const Words('Actions'), scope: scope),
  ],
  mode: mode,
  json: <String, Object?>{
    'components': <Object?>[
      <String, Object?>{
        'id': 'one',
        'offset': <Object?>[0, 0, 0],
        'data': <String, Object?>{'type': 'button', 'actions': actions},
      },
    ],
    'actions': <String, Object?>{'greet': <Object?>[]},
  },
);

Map<String, Object?> _command(String command) => <String, Object?>{
  'type': 'command',
  'command': command,
  'source': 'player',
};

void main() {
  test('an action opens in place, changes and comes back with undo', () async {
    final ScreenDriver screen = await _open(<Object?>[
      _command('warp shop'),
      _command('spawn'),
    ]);
    await screen.press('1. Command warp shop');
    await screen.edit('Command', 'warp home');
    await screen.press('Server console');
    expect(screen.value('$_list[0].command'), 'warp home');
    expect(screen.value('$_list[0].source'), 'server');
    expect(screen.value('$_list[1].command'), 'spawn');
    await screen.choose('Click trigger', 'Sneak + left click');
    expect(screen.value('$_list[0].trigger'), 'shift_left_click');
    await screen.undo();
    expect(screen.isWritten('$_list[0].trigger'), isFalse);
    screen.page.mustBeSound();
  });

  test('a new action opens and can be deleted and brought back', () async {
    final ScreenDriver screen = await _open(<Object?>[]);
    expect(screen.shows('Nothing here yet'), isTrue);
    await screen.press('Add action');
    await screen.press('Sound');
    expect(screen.value('$_list[0].type'), 'sound');
    await screen.edit('Volume', '1.5');
    expect(screen.value('$_list[0].volume'), 1.5);
    await screen.choose('Category', 'Weather');
    expect(screen.value('$_list[0].source'), 'weather');
    await screen.press('Delete 1. Sound');
    expect(screen.value(_list), isEmpty);
    await screen.press('Undo');
    expect(screen.value('$_list[0].source'), 'weather');
  });

  test('the keys of a list copy and delete an entry', () async {
    final ScreenDriver screen = await _open(<Object?>[
      _command('warp shop'),
      _command('spawn'),
    ]);
    await screen.focus('1. Command warp shop');
    await screen.key('d', mod: true);
    expect(screen.value(_list), hasLength(3));
    expect(screen.focusedName, '2. Command warp shop');
    await screen.key('Delete');
    await screen.key('Backspace');
    expect(screen.value(_list), <Object?>[_command('warp shop')]);
    expect(screen.focusedName, '1. Command warp shop');
    await screen.undo();
    expect(screen.value(_list), hasLength(2));
    await screen.undo();
    expect(screen.value(_list), hasLength(3));
  });

  test('presets start from the menus of the workspace', () async {
    final ScreenDriver screen = await _open(<Object?>[]);
    await screen.press('Add action');
    await screen.press('Presets');
    await screen.press('Close');
    expect(screen.value('$_list[0].mode'), 'close');
    expect(screen.shows('Close'), isTrue);
  });

  test('another type keeps what all have and remembers the rest', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{
        ..._command('warp shop'),
        'trigger': 'left_click',
        'when': 'viewer.health > 5',
      },
    ]);
    await screen.press('1. Command warp shop');
    await screen.choose('Type', 'Message');
    expect(screen.isWritten('$_list[0].command'), isFalse);
    expect(screen.value('$_list[0].trigger'), 'left_click');
    expect(screen.value('$_list[0].when'), 'viewer.health > 5');
    await screen.edit('Message', '&aHello');
    await screen.choose('Type', 'Command');
    expect(screen.value('$_list[0].command'), 'warp shop');
    await screen.choose('Type', 'Message');
    expect(screen.value('$_list[0].message'), '&aHello');
  });

  test('what follows a navigation is said not to run', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{'type': 'navigate', 'mode': 'back'},
      _command('spawn'),
    ]);
    const String warning =
        'Navigation is terminal: actions below it in this list do not run.';
    expect(screen.page.outline, contains(warning));
    await screen.press('1. Navigate Back');
    expect(screen.shows(warning), isTrue);
    expect(screen.control('Target menu'), isNull);
    await screen.choose('Mode', 'Push');
    await screen.edit('Target menu', 'shops/main');
    expect(screen.value('$_list[0].target'), 'shops/main');
  });

  test('Simple offers no flow, Advanced does', () async {
    final ScreenDriver simple = await _open(
      <Object?>[],
      mode: EditorMode.simple,
    );
    await simple.press('Add action');
    expect(simple.menuItems, isNot(contains('Flow')));
    final ScreenDriver advanced = await _open(<Object?>[]);
    await advanced.press('Add action');
    expect(advanced.menuItems, contains('Flow'));
    await advanced.press('Flow');
    await advanced.press('If');
    expect(advanced.value('$_list[0].type'), 'if');
  });

  test(
    'an action inside of others shows what counts without a value',
    () async {
      final ScreenDriver screen = await _open(<Object?>[
        <String, Object?>{
          'type': 'if',
          'when': 'true',
          'then': <Object?>[
            <String, Object?>{'type': 'command', 'command': 'warp'},
          ],
        },
      ]);
      await screen.press('1. If true');
      await screen.press('1. Command warp');
      final WorkChoice<int> runAs = screen.page
          .widgets<WorkChoice<int>>()
          .singleWhere(
            (WorkChoice<int> choice) =>
                choice.label?.startsWith('Run as') ?? false,
          );
      expect(runAs.options[runAs.value!].label, 'Player');
    },
  );

  test('lists inside each other are lists as well', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{
        'type': 'switch',
        'on': 'viewer.world',
        'cases': <String, Object?>{'world': <Object?>[]},
        'default': <Object?>[],
      },
      <String, Object?>{
        'type': 'parallel',
        'branches': <Object?>[
          <Object?>[_command('one')],
        ],
      },
    ]);
    await screen.press('1. Switch viewer.world');
    await screen.type('Add', 'nether');
    await screen.key('Enter');
    expect(screen.value('$_list[0].cases'), <String, Object?>{
      'world': <Object?>[],
      'nether': <Object?>[],
    });
    await screen.press('Rename nether');
    await screen.type('Name', 'world_nether');
    await screen.key('Enter');
    expect(screen.isWritten('$_list[0].cases.world_nether'), isTrue);
    await screen.press('Delete world');
    expect(screen.isWritten('$_list[0].cases.world'), isFalse);

    await screen.press('2. At the same time');
    await screen.press('Add branch');
    expect(screen.value('$_list[1].branches'), hasLength(2));
    await screen.press('1. Branch Command');
    await screen.press('1. Command one');
    await screen.edit('Command', 'two');
    expect(screen.value('$_list[1].branches[0][0].command'), 'two');
  });

  test('a list deep inside has a page and a way back', () async {
    Object? deep = <Object?>[_command('bottom')];
    for (int level = 0; level < 4; level++) {
      deep = <Object?>[
        <String, Object?>{'type': 'repeat', 'times': 2, 'steps': deep},
      ];
    }
    final ScreenDriver screen = await _open(deep! as List<Object?>);
    for (int level = 0; level < 4; level++) {
      // Every list has one entry, and the innermost open one is the last.
      screen.page.button(RegExp('^1. Repeat')).last.tap();
      await screen.settle();
    }
    expect(screen.control('Command'), isNull);
    await screen.press('1 action');
    await screen.press('1. Command bottom');
    await screen.edit('Command', 'top');
    expect(
      screen.value('$_list[0].steps[0].steps[0].steps[0].steps[0].command'),
      'top',
    );
    await screen.press('Back: 1. Repeat');
    expect(screen.control('Back: 1. Repeat'), isNull);
  });

  test('a named action is one of the document', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{'type': 'call', 'action': ''},
    ]);
    await screen.press('1. Named action');
    await screen.focus('Named action');
    await screen.key('ArrowDown');
    await screen.key('Enter');
    expect(screen.value('$_list[0].action'), 'greet');
  });

  test('a list that is none leads to the code', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{'type': 'delay', 'ticks': 20},
      <String, Object?>{'type': 'repeat', 'times': 1, 'steps': 'warp'},
    ]);
    await screen.press('2. Repeat 1 x');
    expect(screen.shows('Cannot be read'), isTrue);
    await screen.press('Open Code');
    expect(screen.session.open!.store.view, EditorView.code);
  });

  test('a type without controls shows what the file has', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{'type': 'economy', 'amount': 5},
      <String, Object?>{'type': 'surface', 'surface': 'welcome'},
    ]);
    await screen.press('1. economy');
    await screen.edit('amount', '7');
    expect(screen.value('$_list[0].amount'), 7);
    await screen.press('2. Surface');
    await screen.edit('Surface document', 'bye');
    expect(screen.value('$_list[1].surface'), 'bye');
  });
}
