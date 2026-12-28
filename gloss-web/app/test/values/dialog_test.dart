import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const String _dialog = 'components[0].data.actions[0]';

Future<ScreenDriver> _open(Map<String, Object?> dialog) async {
  final ScreenDriver screen = await openRows(
    WorkspaceDocKind.menu,
    const <RowSpec>[
      ActionRows(JsonPath('components[0].data.actions'), Words('Actions')),
    ],
    json: <String, Object?>{
      'components': <Object?>[
        <String, Object?>{
          'id': 'one',
          'offset': <Object?>[0, 0, 0],
          'data': <String, Object?>{
            'type': 'button',
            'actions': <Object?>[
              <String, Object?>{'type': 'dialog', ...dialog},
            ],
          },
        },
      ],
    },
  );
  await screen.press('1. Dialog ${dialog['title']}');
  return screen;
}

Map<String, Object?> _button(String label) => <String, Object?>{
  'label': label,
  'actions': <Object?>[],
};

void main() {
  test('a kind with two buttons gets the second one', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'title': 'Sure?',
      'kind': 'notice',
      'buttons': <Object?>[_button('Yes')],
    });
    expect(screen.control('Add button'), isNull);
    await screen.choose('Dialog kind', 'Confirmation');
    expect(screen.value('$_dialog.kind'), 'confirmation');
    expect(screen.value('$_dialog.buttons'), <Object?>[
      _button('Yes'),
      _button('Cancel'),
    ]);
    expect(screen.control('Columns'), isNull);
    await screen.undo();
    expect(screen.value('$_dialog.buttons'), hasLength(1));
    await screen.choose('Dialog kind', 'Several buttons');
    await screen.edit('Columns', '3');
    expect(screen.value('$_dialog.columns'), 3);
    screen.page.mustBeSound();
  });

  test('texts can be added and moved', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'title': 'News',
      'body': <Object?>[
        <String, Object?>{'text': 'First'},
      ],
    });
    await screen.press('Add text');
    await screen.edit('Text', 'Second');
    await screen.edit('Width', '300');
    expect(screen.value('$_dialog.body[1]'), <String, Object?>{
      'text': 'Second',
      'width': 300,
    });
    await screen.type('Width', '2000');
    expect(screen.shows('At most 1024'), isTrue);
    expect(screen.value('$_dialog.body[1].width'), 300);
  });

  test('an input has the settings of its control', () async {
    final ScreenDriver screen = await _open(<String, Object?>{'title': 'Ask'});
    await screen.press('Add input');
    expect(screen.value('$_dialog.inputs[0].key'), 'input1');
    await screen.edit('Text length', '64');
    await screen.choose('Input type', 'Slider');
    expect(screen.control('Text length'), isNull);
    expect(screen.isWritten('$_dialog.inputs[0].maxLength'), isFalse);
    await screen.edit('End', '20');
    expect(screen.value('$_dialog.inputs[0].end'), 20);
    await screen.choose('Input type', 'Text');
    expect(screen.value('$_dialog.inputs[0].maxLength'), 64);

    await screen.choose('Input type', 'Options');
    await screen.press('Add option');
    await screen.edit('Id', 'blue');
    expect(screen.value('$_dialog.inputs[0].options[1].id'), 'blue');
    await screen.choose('Initial value', 'blue');
    expect(screen.value('$_dialog.inputs[0].initial'), 'blue');

    await screen.press('Add input');
    expect(screen.value('$_dialog.inputs[1].key'), 'input2');
    await screen.choose('Input type', 'Checkbox');
    await screen.press('Initial value');
    expect(screen.value('$_dialog.inputs[1].initial'), true);
  });

  test('a button has actions of its own that no click starts', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'title': 'Ask',
      'inputs': <Object?>[
        <String, Object?>{'key': 'amount', 'type': 'text', 'label': 'Amount'},
      ],
      'buttons': <Object?>[_button('Buy')],
    });
    await screen.press('1. Buy');
    await screen.press('Add action');
    expect(screen.menuItems, isNot(contains('Presets')));
    await screen.press('Command');
    expect(screen.control('Click trigger'), isNotNull);
    await screen.type('Command', 'buy');
    expect(screen.value('$_dialog.buttons[0].actions[0].command'), 'buy');
    await screen.type('Condition', 'input.');
    expect(screen.page.outline, contains('input.amount'));
  });

  test('an exit button comes and goes', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'title': 'Pick',
      'kind': 'multi_action',
      'buttons': <Object?>[_button('One')],
    });
    await screen.press('Exit button');
    await screen.edit('Tooltip', 'Leave');
    expect(screen.value('$_dialog.exitButton.tooltip'), 'Leave');
    await screen.press('Exit button');
    expect(screen.isWritten('$_dialog.exitButton'), isFalse);
  });
}
