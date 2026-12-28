/// Prompts, dialogs and books that a chest opens while somebody plays with it.
library;

import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/anvil.dart';
import 'package:gloss_editor/stage/hud/parts/book.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/stage/hud/parts/dialog.dart';
import 'package:gloss_editor/stage/hud/parts/sign.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

typedef _Json = Map<String, Object?>;

_Json _message(String text) => <String, Object?>{
  'type': 'message',
  'message': text,
};

/// A chest whose first slot runs [actions], opened and pressed.
Future<ScreenDriver> _press(List<_Json> actions) async {
  final ScreenDriver screen = await openHud(
    WorkspaceDocKind.inventory,
    <String, Object?>{
      'schemaVersion': 1,
      'revision': 1,
      'title': 'Shop',
      'resolution': '9x1',
      'mask': <String>['#########'],
      'keys': <String, Object?>{},
      'slots': <String, Object?>{
        '0': <String, Object?>{
          'type': 'button',
          'icon': <String, Object?>{
            'type': 'item',
            'item': 'minecraft:stone',
            'name': 'Go',
          },
          'actions': actions,
        },
      },
    },
  );
  screen.page.run(() => screen.session.showView(EditorView.preview));
  await screen.settle();
  await screen.pressStage('Slot 0, Go');
  return screen;
}

extension on ScreenDriver {
  HudState get now => onScreen;
  List<String> get said => <String>[...?now.chat?.spoken];

  /// Presses the spot called [id] of a screen that has room for everything.
  Future<void> spot(Object id, {double share = .5}) {
    final HudSheet on = onScreen.lay(HudSheet(sheet.font, 640, 480));
    final HudSpot spot = on.spots.lastWhere((HudSpot spot) => spot.id == id);
    page.run(
      () => page.widgets<HudView>().single.onPress!(
        HudPress(
          spot.x + spot.width * share,
          spot.y + spot.height / 2,
          on,
          spot: spot,
        ),
      ),
    );
    return settle();
  }
}

void main() {
  group('an anvil', () {
    _Json prompt({String initial = ''}) => <String, Object?>{
      'type': 'prompt',
      'kind': 'anvil',
      'var': 'name',
      'label': 'Your &4name',
      'initial': initial,
      'then': <_Json>[_message('Hi {{ input.value }}, {{ session.name }}')],
    };

    test('gives its text to what follows', () async {
      final ScreenDriver screen = await _press(<_Json>[
        prompt(),
        _message('never'),
      ]);
      expect((screen.now.window! as HudAnvil).title.plain, 'Your name');
      expect((screen.now.window! as HudAnvil).paper.name, 'Paper');
      await screen.type('Your name', 'Sun');
      expect((screen.now.window! as HudAnvil).result?.name, 'Sun');
      await screen.spot(HudAnvil.taken);
      expect(screen.now.window, isNull);
      expect(screen.said, <String>['Hi Sun, Sun']);
      screen.expectNothingWrong();
    });

    test('has no result while the name is the one it had', () async {
      final ScreenDriver screen = await _press(<_Json>[prompt(initial: 'Sun')]);
      expect((screen.now.window! as HudAnvil).typed.text, 'Sun');
      expect((screen.now.window! as HudAnvil).result, isNull);
      await screen.type('Your name', '');
      expect((screen.now.window! as HudAnvil).result?.name, 'Paper');
    });

    test('is over with Escape, and the chest is closed', () async {
      final ScreenDriver screen = await _press(<_Json>[prompt()]);
      await screen.key('Escape');
      expect(screen.now.window, isNull);
      expect(screen.said, <String>['[Gloss]: Input timed out.']);
    });
  });

  group('a sign', () {
    final List<_Json> actions = <_Json>[
      <String, Object?>{
        'type': 'prompt',
        'var': 'line',
        'label': 'Where to?',
        'initial': 'One\nTwo',
        'timeoutTicks': 100,
        'then': <_Json>[_message('To {{ input.value }}')],
      },
    ];

    test('joins its lines', () async {
      final ScreenDriver screen = await _press(actions);
      final HudSign sign = screen.now.window! as HudSign;
      expect(sign.lines.map((HudTyped line) => line.text), <String>[
        'One',
        'Two',
        '',
        '',
      ]);
      expect(screen.said, <String>['Where to?']);
      await screen.type('Line 4', ' three ');
      await screen.spot(HudSign.done);
      expect(screen.said, <String>['Where to?', 'To One Two three']);
    });

    test('goes from line to line with the keys', () async {
      final ScreenDriver screen = await _press(actions);
      Iterable<int> written() => (screen.now.window! as HudSign).lines.indexed
          .where(((int, HudTyped) line) => line.$2.caret != null)
          .map(((int, HudTyped) line) => line.$1);
      expect(written(), <int>[0]);
      await screen.key('ArrowUp');
      expect(written(), <int>[3]);
      await screen.key('ArrowDown');
      await screen.key('Enter');
      expect(written(), <int>[1]);
      await screen.spot(HudSign.line(1));
      expect(written(), <int>[1]);
    });

    test('takes no letter that does not fit', () async {
      final ScreenDriver screen = await _press(actions);
      await screen.type('Line 1', 'W' * 15);
      await screen.type('Line 1', 'W' * 16);
      expect((screen.now.window! as HudSign).lines.first.text, 'W' * 15);
    });

    test('ends when nobody answers', () async {
      final ScreenDriver screen = await _press(actions);
      final int before = screen.session.playback.ms;
      await screen.at(before + 99 * 50);
      expect(screen.now.window, isA<HudSign>());
      await screen.at(before + 100 * 50);
      expect(screen.now.window, isNull);
      expect(screen.said.last, '[Gloss]: Input timed out.');
    });
  });

  test('a question in chat takes the next message', () async {
    final ScreenDriver screen = await _press(<_Json>[
      <String, Object?>{
        'type': 'prompt',
        'kind': 'chat',
        'var': 'note',
        'label': 'What is new?',
        'initial': 'Nothing',
        'then': <_Json>[_message('Noted: {{ input.value }}')],
      },
    ]);
    expect(screen.now.window, isNull);
    expect(screen.now.chat!.open, isTrue);
    expect(screen.said, <String>['Nothing', 'What is new?']);
    await screen.spot('chat-suggestion');
    expect(screen.now.chat!.typed!.text, 'Nothing');
    await screen.key('Enter');
    expect(screen.now.chat!.open, isFalse);
    expect(screen.said.last, 'Noted: Nothing');
  });

  group('a dialog', () {
    _Json dialog([_Json more = const <String, Object?>{}]) => <String, Object?>{
      'type': 'dialog',
      'kind': 'multi_action',
      'title': 'Order',
      'body': <_Json>[
        <String, Object?>{'text': 'What do you want?'},
      ],
      'inputs': <_Json>[
        <String, Object?>{'key': 'name', 'label': 'Name'},
        <String, Object?>{'key': 'gift', 'type': 'boolean', 'label': 'Gift'},
        <String, Object?>{
          'key': 'size',
          'type': 'single_option',
          'label': 'Size',
          'options': <_Json>[
            <String, Object?>{'id': 's', 'label': 'Small'},
            <String, Object?>{'id': 'l', 'label': 'Large'},
          ],
        },
        <String, Object?>{
          'key': 'count',
          'type': 'number_range',
          'label': 'Count',
          'start': 1,
          'end': 9,
          'step': 1,
          'initial': 1,
        },
      ],
      'buttons': <_Json>[
        <String, Object?>{
          'label': 'Buy',
          'actions': <_Json>[
            _message(
              '{{ input.name }} {{ input.gift }} {{ input.size }} '
              '{{ input.count }}',
            ),
          ],
        },
      ],
      'exitButton': <String, Object?>{
        'label': 'Leave',
        'actions': <_Json>[_message('Left')],
      },
      ...more,
    };

    test('gives every answer to its button, and the chest is back', () async {
      final ScreenDriver screen = await _press(<_Json>[dialog()]);
      expect(screen.now.window, isA<HudDialog>());
      expect(screen.now.window!.spoken, contains('Size: Small'));
      expect(screen.now.window!.spoken, contains('Count: 1'));
      await screen.type('Name', 'Alex');
      await screen.spot('dialog-input-1');
      await screen.spot('dialog-input-2');
      await screen.spot('dialog-input-3', share: 1);
      expect(screen.now.window!.spoken, contains('Size: Large'));
      expect(screen.now.window!.spoken, contains('Count: 9'));
      await screen.spot('dialog-button-0');
      expect(screen.now.window, isA<HudChest>());
      expect(screen.said, <String>['Alex true l 9']);
      screen.expectNothingWrong();
    });

    test('Escape is a press on the exit button', () async {
      final ScreenDriver screen = await _press(<_Json>[dialog()]);
      await screen.key('Escape');
      expect(screen.said, <String>['Left']);
    });

    test('without escape it stays, until its time is over', () async {
      final ScreenDriver screen = await _press(<_Json>[
        dialog(<String, Object?>{
          'escape': false,
          'timeoutTicks': 40,
          'onTimeout': <_Json>[_message('Too late')],
        }),
      ]);
      await screen.key('Escape');
      expect(screen.now.window, isA<HudDialog>());
      await screen.at(screen.session.playback.ms + 2000);
      expect(screen.said, <String>['Too late']);
    });
  });

  test('a book turns its pages, and the actions go on behind it', () async {
    final ScreenDriver screen = await _press(<_Json>[
      <String, Object?>{
        'type': 'book',
        'pages': <String>['First', 'Second'],
      },
      _message('after'),
    ]);
    expect((screen.now.window! as HudBook).text.plain, 'First');
    expect((screen.now.window! as HudBook).text.runs.first.color, 0);
    expect(screen.said, <String>['after']);
    await screen.pressStage('Next page');
    expect((screen.now.window! as HudBook).text.plain, 'Second');
    expect(screen.hud('Next page'), isNull);
    await screen.pressStage('Done');
    expect(screen.now.window, isNull);
  });
}
