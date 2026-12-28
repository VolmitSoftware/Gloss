/// The presets: every collection with the settings of its kind, what a preset
/// takes over, and what reaches the file.
library;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:gloss_editor/kinds/presets/preset_document.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/page_rows.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'containers_screen.dart';

const PartRef _boards = PartRef('collections', 'boards');
PartRef _preset(String name, [PartRef collection = _boards]) =>
    PartRef('presets', name, within: collection);

Map<String, Object?> _catalog() => <String, Object?>{
  'schemaVersion': 1,
  'revision': 3,
  'defaults': <String, Object?>{
    'boards': <String, Object?>{
      'priority': 5,
      'presentation': <String, Object?>{'title': 'Shared'},
      'mine': 1,
    },
  },
  'presets': <String, Object?>{
    'boards': <String, Object?>{
      'base': <String, Object?>{
        'values': <String, Object?>{
          'presentation': <String, Object?>{
            'lines': <Object?>['One', 'Two'],
          },
        },
      },
      'event': <String, Object?>{
        'extends': 'base',
        'values': <String, Object?>{
          'presentation': <String, Object?>{'title': 'Event'},
        },
      },
    },
  },
};

Future<ScreenDriver> _open([Map<String, Object?>? json, double width = 1440]) =>
    openKind(WorkspaceDocKind.presets, json: json ?? _catalog(), width: width);

String _value(ScreenDriver screen, String field) =>
    screen.page.field(field).value;

/// What the menu of Extends offers.
List<String> _parents(ScreenDriver screen) => <String>[
  for (final ArcaneSelectOption option
      in screen.page
          .widgets<ArcaneSelect>()
          .firstWhere((ArcaneSelect select) => select.ariaLabel == 'Extends')
          .options)
    option.label,
];

void main() {
  test(
    'every kind of document has a collection with its own settings',
    () async {
      final ScreenDriver screen = await _open();
      final List<OpenPart> collections = screen.tree.entries(
        screen.group('collections'),
      );
      expect(collections, hasLength(presetKinds.length));
      expect(presetKinds, hasLength(WorkspaceDocKind.values.length - 1));
      for (final OpenPart collection in collections) {
        expect(collection.page.groups, isNotEmpty, reason: '${collection.ref}');
        final Set<String> ids = <String>{
          for (final GroupSpec group in collection.page.groups) group.id,
        };
        expect(
          ids,
          hasLength(collection.page.groups.length),
          reason: '${collection.ref}',
        );
        await screen.openPart(collection.ref);
        expect(screen.page.faults, isEmpty, reason: '${collection.ref}');
      }
    },
  );

  test('a preset shows what it inherits and goes back to it', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(_preset('event'));
    expect(_value(screen, 'Title'), 'Event');
    expect(
      screen.file('presets.boards.event.values.presentation.lines'),
      isNull,
    );
    await screen.press('Reset Title');
    expect(_value(screen, 'Title'), 'Shared');
    expect(screen.file('presets.boards.event.values'), isEmpty);
    await screen.undo();
    expect(_value(screen, 'Title'), 'Event');
  });

  test('a changed line takes the whole list over', () async {
    final ScreenDriver screen = await _open();
    final PartRef event = _preset('event');
    await screen.openPart(event);
    final OpenPart part = screen.tree.find(event)!;
    final PageGroup lines = PageRows.read(part, screen.tree).groups.firstWhere(
      (PageGroup group) =>
          group.rows.any((PageRow row) => row.spec.path.text.endsWith('lines')),
    );
    expect(lines.set, lessThan(lines.rows.length));
    final PresetDocument values = PresetContext(part.context).document;
    expect(values.read(const JsonPath('presentation.lines')), <Object?>[
      'One',
      'Two',
    ]);
    screen.page.run(
      () => values.write(
        const JsonPath('presentation.lines[1]'),
        'Second',
        step: 'change line',
      ),
    );
    await screen.settle();
    expect(
      screen.file('presets.boards.event.values.presentation'),
      <String, Object?>{
        'title': 'Event',
        'lines': <Object?>['One', 'Second'],
      },
    );
    expect(
      screen.file('presets.boards.base.values.presentation.lines'),
      <Object?>['One', 'Two'],
    );
  });

  test('a value typed on a collection reaches its defaults', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(_boards);
    await screen.edit('Title', 'Everywhere');
    expect(screen.file('defaults.boards.presentation.title'), 'Everywhere');
    expect(screen.shows('Other keys'), isTrue);
    await screen.undo();
    expect(screen.file(''), _catalog());
  });

  test('a new preset asks for its name once', () async {
    final ScreenDriver screen = await _open();
    const PartRef names = PartRef('collections', 'names');
    await screen.add('presets', within: names);
    expect(screen.shows('Add preset'), isTrue);
    await screen.press('Add');
    expect(
      screen.shows('Enter a name without slashes or consecutive dots.'),
      isTrue,
    );
    await screen.type('Name', 'short');
    await screen.key('Enter');
    expect(screen.file('presets.names'), <String, Object?>{
      'short': <String, Object?>{'values': <String, Object?>{}},
    });
    expect(screen.session.ui.part, _preset('short', names));
    expect(screen.session.ui.dialog, isNull);

    await screen.add('presets', within: names);
    await screen.type('Name', 'short');
    await screen.press('Add');
    expect(
      screen.shows('That preset name already exists in this collection.'),
      isTrue,
    );
  });

  test('a copy asks for its own name and keeps the values', () async {
    final ScreenDriver screen = await _open();
    final PartRef event = _preset('event');
    await screen.openPart(event);
    screen.page.run(() => screen.tree.duplicate(screen.tree.find(event)!));
    await screen.settle();
    expect(_value(screen, 'Name'), 'event-2');
    await screen.press('Add');
    expect(
      screen.file('presets.boards.event-2'),
      screen.file('presets.boards.event'),
    );
    expect(screen.session.ui.part, _preset('event-2'));
  });

  test('Extends offers no preset that would lead in a circle', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(_preset('base'));
    expect(_parents(screen), <String>['None']);
    await screen.openPart(_preset('event'));
    expect(_parents(screen), <String>['None', 'base']);
    await screen.choose('Extends', 'None');
    expect(screen.file('presets.boards.event.extends'), isNull);
  });

  test('something else in the place of the values can be repaired', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'schemaVersion': 1,
      'revision': 1,
      'defaults': <String, Object?>{'names': 4},
      'presets': <String, Object?>{
        'names': <String, Object?>{'odd': 'text'},
      },
    });
    const PartRef names = PartRef('collections', 'names');
    await screen.openPart(names);
    expect(_value(screen, 'Value'), '4');
    await screen.openPart(_preset('odd', names));
    expect(_value(screen, 'Value'), 'text');
  });

  test('the page of the file leads to what is in it', () async {
    final ScreenDriver screen = await _open();
    await screen.press('event');
    expect(screen.session.ui.part, _preset('event'));
  });
}
