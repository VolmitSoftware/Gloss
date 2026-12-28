import 'package:arcane_ui/workbench.dart' show WorkText;
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/logic/validation.dart' show HuiIssue;
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'menus_screen.dart';

import 'package:gloss_editor/state/editor_store.dart'
    show StoreSelection, StoreNames;

/// What a menu, a component, several components, a look and a named action
/// can be told on their pages in Properties.
void main() {
  Map<String, Object?> called(String action) => <String, Object?>{
    'type': 'call',
    'action': action,
  };

  Future<ScreenDriver> contents({
    Object? json,
    EditorMode mode = EditorMode.advanced,
  }) async {
    final ScreenDriver screen = await openMenu(
      json: json ?? threeButtons,
      mode: mode,
    );
    await screen.press('Contents');
    return screen;
  }

  group('the menu', () {
    test('stands where it is told, in one step for each number', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.type('Offset X', '0.123456789');
      expect(
        screen.page.role('spinbutton', 'Offset X').value,
        '0.123456789',
        reason: 'the field is not changed under the hands',
      );
      await screen.leave();
      expect(screen.page.role('spinbutton', 'Offset X').value, '0.1235');
      await screen.type('Offset X', '1e99');
      expect(screen.shows('At most 30000000'), isTrue);
      await screen.edit('Offset X', '1.25');
      expect(screen.file('offset'), <num>[1.25, 1.7, 2.5]);
      expect(screen.steps, 1);
      await screen.type('Offset X', 'far');
      expect(screen.shows('Enter a number'), isTrue);
      expect(screen.file('offset'), <num>[1.25, 1.7, 2.5]);
      await screen.leave();
      await screen.press('Reset Offset');
      expect(screen.file('offset'), <num>[0, 1.7, 2.5]);
    });

    test('has a distance only while it is not unlimited', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      expect(screen.control('Max distance'), isNull);
      await screen.press('Max distance Unlimited');
      expect(screen.file('maxDistance'), 8);
      await screen.edit('Max distance', '-1');
      expect(screen.file('maxDistance'), 8);
      await screen.edit('Max distance', '12.5');
      expect(screen.file('maxDistance'), 12.5);
      await screen.press('Unlimited');
      expect(screen.file(''), isNot(contains('maxDistance')));
    });

    test('says that a locked one still turns', () async {
      const String note =
          'Position stays locked, but look changes can still turn it.';
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.press('Lock position');
      expect(screen.shows(note), isFalse);
      await screen.press('Follow player');
      expect(screen.shows(note), isTrue);
    });

    test('starts with the variables that it is given', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.press('Variables');
      await screen.type('Add', 'page');
      await screen.key('Enter');
      await screen.edit('page', '1 + 1');
      expect(screen.file('vars'), <String, Object?>{'page': '1 + 1'});
    });

    test('says what it is called on the server', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.press('On the server');
      final String id = screen.store.menuId;
      expect(screen.shows('plugins/Gloss/menus/$id.json'), isTrue);
      expect(screen.shows('/gloss menu open $id'), isTrue);
      expect(screen.shows('gloss.menus.open + gloss.open.$id'), isTrue);
    });
  });

  group('a component', () {
    test('keeps its selection and its page under a new id', () async {
      final ScreenDriver screen = await contents();
      await screen.press('one');
      expect(screen.store.selectionIds, <String>{'one'});
      await screen.edit('Id', 'two');
      expect(screen.shows('Another component already uses this id.'), isTrue);
      expect(screen.file('components[0].id'), 'one');
      await screen.edit('Id', 'Front Door');
      expect(screen.file('components[0].id'), screen.store.selectedId);
      expect(screen.session.ui.part.key, screen.store.selectedId);
      expect(screen.steps, 1);
    });

    test('gets a hitbox of its own and gives it back', () async {
      final ScreenDriver screen = await contents();
      await screen.press('one');
      await screen.press('Hitbox');
      expect(screen.control('Width'), isNull);
      await screen.press('Custom size');
      expect(screen.file('components[0].data.hitbox.width'), isNotNull);
      await screen.edit('Width', '1.5');
      expect(screen.file('components[0].data.hitbox.width'), 1.5);
      await screen.press('Custom size');
      expect(screen.file('components[0].data'), isNot(contains('hitbox')));
    });

    test('that is a toggle takes one placeholder and copies icons', () async {
      final ScreenDriver screen = await contents(
        json: menuOf(<Object?>[
          <String, Object?>{
            'id': 'fly',
            'offset': <num>[0, 0, 0],
            'data': <String, Object?>{
              'type': 'toggle',
              'condition': 'flying',
              'expectedValue': 'true',
              'trueIcon': <String, Object?>{'type': 'text', 'text': 'On'},
              'falseIcon': <String, Object?>{'type': 'text', 'text': 'Off'},
              'trueActions': <Object?>[],
              'falseActions': <Object?>[],
            },
          },
        ]),
      );
      await screen.press('fly');
      await screen.press('Placeholders');
      await screen.press(screen.menuItems.first);
      expect(
        screen.file('components[0].data.condition'),
        allOf(startsWith('%'), endsWith('%')),
      );
      await screen.press('Copy from the other icon');
      expect(screen.file('components[0].data.trueIcon.text'), 'Off');
      expect(screen.shows('Copied the false icon onto the true icon'), isTrue);
    });

    test('with tabs has a list of pages with ids of their own', () async {
      final ScreenDriver screen = await contents(
        json: menuOf(<Object?>[
          <String, Object?>{
            'id': 'pages',
            'offset': <num>[0, 0, 0],
            'data': <String, Object?>{
              'type': 'tabs',
              'var': 'page',
              'tabs': <Object?>[
                <String, Object?>{'id': 'home', 'label': 'Home'},
              ],
            },
          },
        ]),
      );
      await screen.press('pages');
      await screen.press('Add page');
      expect(screen.file('components[0].data.tabs[1].id'), 'tab-2');
      await screen.edit('Label', 'Warps');
      expect(screen.file('components[0].data.tabs[1].label'), 'Warps');
    });

    test('keeps the line breaks of its label', () async {
      final ScreenDriver screen = await contents(
        json: menuOf(<Object?>[
          <String, Object?>{
            'id': 'volume',
            'offset': <num>[0, 0, 0],
            'data': <String, Object?>{
              'type': 'slider',
              'label': '&7Volume\n&f{value}',
            },
          },
        ]),
      );
      await screen.press('volume');
      expect(
        screen.page.widgets<WorkText>().firstWhere((WorkText field) {
          return field.label == 'Label';
        }).maxLines,
        greaterThan(1),
      );
      await screen.edit('Label', '&7Volume\n&f{value}%');
      expect(screen.file('components[0].data.label'), '&7Volume\n&f{value}%');
    });

    test('takes a highlight beyond its slider and warns', () async {
      final ScreenDriver screen = await contents(json: threeButtons);
      await screen.press('one');
      await screen.press('Highlight 1 set');
      // The slider and its field share the name.
      screen.page
          .role('spinbutton')
          .all
          .firstWhere((PageFind field) => field.name == 'Highlight modifier')
          .edit('2');
      await screen.leave();
      expect(screen.file('components[0].data.highlightModifier'), 2);
      expect(
        screen.store.issues.map((HuiIssue issue) => issue.path),
        contains('components[0].data.highlightModifier'),
      );
    });

    test('of another type has other settings', () async {
      final ScreenDriver screen = await contents(json: menuOf(<Object?>[]));
      for (final (String type, String own) in const <(String, String)>[
        ('Slider', 'Maximum'),
        ('Text field', 'Initial value'),
        ('List', 'Page size'),
        ('Tabs', 'Spacing'),
        ('Toggle', 'Expected value'),
        ('Decoration', 'Text'),
      ]) {
        await screen.press('Add to Components');
        await screen.press(type);
        expect(screen.control(own), isNotNull, reason: type);
        expect(screen.control('Other keys'), isNull, reason: type);
      }
      expect(screen.steps, 6);
    });

    test('says once that its text refreshes', () async {
      final ScreenDriver screen = await contents(
        json: menuOf(<Object?>[
          <String, Object?>{
            'id': 'hello',
            'offset': <num>[0, 0, 0],
            'data': <String, Object?>{
              'type': 'decoration',
              'icon': <String, Object?>{'type': 'text', 'text': '%player%'},
            },
          },
        ]),
      );
      await screen.press('hello');
      expect(
        'Uses live functions'.allMatches(screen.page.outline),
        hasLength(1),
      );
    });

    test('keeps what Simple does not show', () async {
      final ScreenDriver screen = await contents(
        json: menuOf(<Object?>[
          <String, Object?>{
            ...button('one', 0, 0),
            'show': "viewer.name == 'Alex'",
          },
        ]),
        mode: EditorMode.simple,
      );
      await screen.press('one');
      expect(screen.control('Show condition'), isNull);
      await screen.edit('Offset X', '1');
      expect(screen.file('components[0].show'), "viewer.name == 'Alex'");
    });
  });

  group('several components', () {
    final List<Object?> actions = <Object?>[
      <String, Object?>{'type': 'command', 'command': '/spawn'},
    ];
    Future<ScreenDriver> three() async {
      final ScreenDriver screen = await contents(
        json: menuOf(<Object?>[
          button('one', -2, 1),
          <String, Object?>{
            ...button('two', 0, 0, actions: actions),
            'show': 'viewer.op',
          },
          button('three', 0.1, 0, actions: actions),
        ]),
      );
      screen.page.run(screen.store.selectAll);
      await screen.settle();
      return screen;
    }

    test('move by the same way in one step', () async {
      final ScreenDriver screen = await three();
      expect(screen.enabled('Move'), isFalse);
      await screen.edit('Offset change X', '0.5');
      await screen.edit('Offset change Z', '-1');
      expect(screen.steps, 0);
      await screen.press('Move');
      expect(screen.offsetOf('one'), <num>[-1.5, 1, -1]);
      expect(screen.offsetOf('three'), <num>[0.6, 0, -1]);
      expect(screen.steps, 1);
      expect(screen.enabled('Move'), isFalse);
      expect(screen.store.selectionIds, hasLength(3));
    });

    test('share one show condition', () async {
      final ScreenDriver screen = await three();
      await screen.edit('Show condition', 'viewer.op');
      for (int at = 0; at < 3; at++) {
        expect(screen.file('components[$at].show'), 'viewer.op');
      }
      await screen.edit('Show condition', '');
      expect(screen.file('components[1]'), isNot(contains('show')));
    });

    test('align, stand in order and leave together', () async {
      final ScreenDriver screen = await three();
      await screen.press('Align horizontal centers');
      expect(screen.offsetOf('one').first, screen.offsetOf('two').first);
      expect(screen.steps, 1);
      await screen.press('Duplicate');
      expect(screen.file('components'), hasLength(6));
      expect(screen.store.selectionIds, hasLength(3));
      await screen.press('Delete');
      expect(screen.file('components'), hasLength(3));
      expect(screen.session.ui.part.isDocument, isTrue);
    });

    test('do not repeat the problems of each one', () async {
      final ScreenDriver screen = await three();
      expect(screen.shows('Hitbox overlaps'), isFalse);
      screen.page.run(() => screen.store.select('two'));
      await screen.settle();
      expect(screen.shows('Hitbox overlaps'), isTrue);
    });
  });

  group('a look', () {
    test('starts with the components of Default and has its own', () async {
      final ScreenDriver screen = await contents();
      await screen.press('Add look');
      expect(screen.file('variants'), hasLength(1));
      expect(screen.file('variants[0].components'), hasLength(3));
      await screen.press('one');
      await screen.edit('Offset X', '0');
      expect(screen.file('variants[0].components[0].offset[0]'), 0);
      expect(screen.file('components[0].offset[0]'), -2);
    });

    test('takes the components of Default again', () async {
      final ScreenDriver screen = await contents(
        json: menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{
            'variants': <Object?>[
              <String, Object?>{
                'id': 'vip',
                'when': "viewer.name == 'Alex'",
                'components': <Object?>[],
              },
            ],
          },
        ),
      );
      await screen.press('vip');
      expect(screen.store.lookComponents, isEmpty);
      await screen.press('Copy components from Default');
      expect(screen.file('variants[0].components[0].id'), 'one');
      expect(screen.offsetOf('one'), <num>[0, 0, 0]);
    });
  });

  test('a named action keeps its callers under another name', () async {
    final ScreenDriver screen = await contents(
      json: menuOf(
        <Object?>[
          button('one', 0, 0, actions: <Object?>[called('greet')]),
        ],
        <String, Object?>{
          'actions': <String, Object?>{'greet': <Object?>[]},
        },
      ),
    );
    await screen.press('greet');
    await screen.edit('Name', 'two words');
    expect(
      screen.shows('Letters, digits, dash and underscore, at most 64'),
      isTrue,
    );
    await screen.edit('Name', 'welcome');
    expect(screen.file('actions'), <String, Object?>{'welcome': <Object?>[]});
    expect(screen.file('components[0].data.actions[0]'), called('welcome'));
    expect(screen.steps, 1);
    await screen.press('Add action');
    expect(screen.file('actions'), hasLength(2));
  });
}
