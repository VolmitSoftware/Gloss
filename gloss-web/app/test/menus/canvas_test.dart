import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_ui.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'menus_screen.dart';

import 'package:gloss_editor/state/editor_store.dart'
    show StoreSelection, StoreDocuments;

void main() {
  test(
    'a press selects, Shift adds and takes away, free space clears',
    () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.tap(screen.of('two'));
      expect(screen.store.selectionIds, <String>{'two'});
      expect(screen.session.ui.part, const PartRef('components', 'two'));

      await screen.tap(screen.of('three'), shift: true);
      expect(screen.store.selectionIds, <String>{'two', 'three'});
      expect(screen.session.ui.part.group, 'several');
      screen.expectText('2 of 3 selected');

      await screen.tap(screen.of('two'), shift: true);
      expect(screen.store.selectionIds, <String>{'three'});
      expect(screen.session.ui.part, const PartRef('components', 'three'));

      await screen.tap(screen.at(0, 1.5));
      expect(screen.store.selectionIds, isEmpty);
      expect(screen.session.ui.part, PartRef.document);
      expect(screen.steps, 0);
    },
  );

  test('a press inside a group keeps it, and Properties shows it', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    screen.page.run(screen.store.selectAll);
    await screen.settle();
    await screen.tap(screen.of('one'));
    expect(screen.store.selectionIds, hasLength(3));
    expect(screen.store.selectedId, 'one');
    screen.expectText('3 components');
  });

  test('a drag moves one component along the grid, in one step', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    await screen.pull(screen.of('two'), screen.on(.52, .31));
    expect(screen.offsetOf('two'), <double>[.5, .3, 0]);
    expect(screen.steps, 1);
    await screen.undo();
    expect(screen.offsetOf('two'), <double>[0, 0, 0]);
  });

  test(
    'Shift ignores the grid while dragging, and the bar says where',
    () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      final Spot from = screen.of('two'), to = screen.on(.523, .311);
      screen.page.run(
        () => screen.input(canvas).onPress!(StagePoint(from.x, from.y)),
      );
      screen.page.run(
        () => screen.input(canvas).onMove!(StagePoint(to.x, to.y, shift: true)),
      );
      await screen.settle();
      expect(screen.offsetOf('two')[0], closeTo(.523, .001));
      screen.expectText('x 0.52 y 0.31 Alt copies, Shift ignores snap');
      screen.page.run(
        () => screen.input(canvas).onRelease!(StagePoint(to.x, to.y)),
      );
      await screen.settle();
      expect(screen.shows('Alt copies, Shift ignores snap'), isFalse);
    },
  );

  test('a group keeps its shape while it moves', () async {
    final ScreenDriver screen = await openMenu(
      json: menuOf(<Object?>[
        button('one', -2, 1),
        button('odd', .013, 0),
        button('far', 3, -2),
      ]),
    );
    await screen.tap(screen.of('one'));
    await screen.tap(screen.of('odd'), shift: true);
    await screen.pull(screen.of('one'), screen.on(-1.8, 1.2));
    expect(screen.offsetOf('one'), <double>[-1.8, 1.2, 0]);
    expect(screen.offsetOf('odd'), <double>[.213, .2, 0]);
    expect(screen.offsetOf('far'), <double>[3, -2, 0]);
    expect(screen.steps, 1);
  });

  test('a drag near another component takes its line', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    // One step of the grid beside the middle of "three".
    await screen.pull(screen.of('one'), screen.on(1.97, 0.4), letGo: false);
    expect(screen.offsetOf('one')[0], 2);
    final Spot end = screen.on(1.97, .4);
    screen.page.run(
      () => screen.input(canvas).onRelease!(StagePoint(end.x, end.y)),
    );
    await screen.settle();
    expect(screen.steps, 1);
  });

  test('Alt copies at the first move and never at a press', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    final Spot two = screen.of('two');
    screen.page.run(() {
      screen.input(canvas).onPress!(StagePoint(two.x, two.y, alt: true));
      screen.input(canvas).onRelease!(StagePoint(two.x, two.y, alt: true));
    });
    await screen.settle();
    expect(screen.store.menu.components, hasLength(3));

    await screen.pull(two, screen.on(0, .5), alt: true);
    expect(screen.store.menu.components, hasLength(4));
    expect(screen.offsetOf('two'), <double>[0, 0, 0]);
    final String copy = screen.store.selectedId!;
    expect(copy, isNot('two'));
    expect(screen.offsetOf(copy)[1], .5);
    expect(screen.steps, 1);
    await screen.undo();
    expect(screen.store.menu.components, hasLength(3));
  });

  test('a band selects while it is drawn, and Shift keeps the rest', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    await screen.pull(screen.at(-3, 1.6), screen.at(.8, -.4));
    expect(screen.store.selectionIds, <String>{'one', 'two'});
    await screen.pull(screen.at(1, -.4), screen.at(3, -1.6), shift: true);
    expect(screen.store.selectionIds, hasLength(3));
    expect(screen.steps, 0);
  });

  test('a hitbox of its own is dragged beside the icon', () async {
    final ScreenDriver screen = await openMenu(
      json: menuOf(<Object?>[
        button(
          'one',
          0,
          0,
          hitbox: <String, Object?>{
            'width': 1,
            'height': .5,
            'offset': <num>[2, 0, 0],
            'anchor': 'menu',
          },
        ),
      ]),
    );
    await screen.pull(screen.at(2, 0), screen.at(2.5, .5));
    expect(screen.file('components[0].data.hitbox.offset'), <num>[2.5, .5, 0]);
    expect(screen.offsetOf('one'), <double>[0, 0, 0]);
    expect(screen.steps, 1);
  });

  test('arrow keys move by a step, Shift by a larger one', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    await screen.tap(screen.of('two'));
    bool press(BoxKey key, {bool shift = false}) =>
        screen.input(canvas).onKey!(KeyPress(key, shift: shift));
    screen.page.run(() {
      expect(press(BoxKey.arrowRight), isTrue);
      expect(press(BoxKey.arrowUp, shift: true), isTrue);
    });
    await screen.settle();
    expect(screen.offsetOf('two'), <double>[.05, .25, 0]);
    expect(screen.steps, 1);
    await screen.undo();
    expect(screen.offsetOf('two'), <double>[0, 0, 0]);
  });

  test('Escape takes a drag back, then the selection, then nothing', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    bool escape({bool shift = false, bool alt = false}) => screen
        .input(canvas)
        .onKey!(KeyPress(BoxKey.escape, shift: shift, alt: alt));
    await screen.pull(screen.of('two'), screen.on(.5, .5), letGo: false);
    expect(screen.offsetOf('two')[0], .5);
    screen.page.run(() => expect(escape(alt: true), isFalse));
    screen.page.run(() => expect(escape(), isTrue));
    await screen.settle();
    expect(screen.offsetOf('two'), <double>[0, 0, 0]);
    expect(screen.store.selectionIds, <String>{'two'});
    screen.page.run(() => expect(escape(), isTrue));
    await screen.settle();
    expect(screen.store.selectionIds, isEmpty);
    screen.page.run(() => expect(escape(), isFalse));
  });

  test('Escape with another key is no Escape', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    await screen.tap(screen.of('two'));
    await screen.key('Escape', shift: true);
    await screen.key('Escape', alt: true);
    await screen.key('Escape', mod: true);
    expect(screen.store.selectionIds, <String>{'two'});

    await screen.tap(screen.of('two'), button: 2);
    expect(screen.menuItems, isNotEmpty);
    await screen.key('Escape');
    expect(screen.menuItems, isEmpty);
    expect(screen.store.selectionIds, <String>{'two'});
    await screen.key('Escape');
    expect(screen.store.selectionIds, isEmpty);
  });

  test('a second finger ends a drag without a change', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    await screen.pull(
      screen.of('two'),
      screen.on(.5, .5),
      touch: true,
      letGo: false,
    );
    final double zoom = screen.view.zoom;
    screen.page.run(() {
      screen.input(canvas).onRelease!(null);
      screen.input(canvas).onTravel!(const StagePoint(400, 300), 0, 0, 1.5);
    });
    await screen.settle();
    expect(screen.offsetOf('two'), <double>[0, 0, 0]);
    expect(screen.view.zoom, closeTo(zoom * 1.5, .001));
  });

  test('a finger on free space looks around, and a tap clears', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    await screen.tap(screen.of('two'), touch: true);
    final Spot before = screen.at(0, 0);
    await screen.pull(screen.at(0, 1.5), screen.at(.5, 1.5), touch: true);
    expect(screen.at(0, 0).x, greaterThan(before.x + 10));
    expect(screen.store.selectionIds, <String>{'two'});
    await screen.tap(screen.at(0, 1.5), touch: true);
    expect(screen.store.selectionIds, isEmpty);
  });

  test('a menu keeps the view that somebody chose', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    final double fitted = screen.view.zoom;
    await screen.press('Zoom in');
    await screen.wait(const Duration(milliseconds: 300));
    final double nearer = screen.view.zoom;
    expect(nearer, greaterThan(fitted * 1.05));
    final String document = screen.store.workspace.activeId!;
    screen.page.run(
      () => screen.store.workspace.create(title: 'other', json: '{}'),
    );
    await screen.settle();
    screen.page.run(() => screen.store.openDocument(document));
    await screen.settle();
    expect(screen.view.zoom, closeTo(nearer, .01));
    await screen.press('Reset view');
    await screen.wait(const Duration(milliseconds: 300));
    expect(screen.view.zoom, closeTo(fitted, .01));
  });

  group('the menu of a right press', () {
    test('on a component changes what is chosen', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.tap(screen.of('two'), button: 2);
      expect(screen.store.selectedId, 'two');
      expect(
        screen.menuItems,
        containsAll(<String>[
          'Properties',
          'Duplicate',
          'Copy JSON',
          'Bring forward',
          'Send backward',
          'Bring to front',
          'Send to back',
          'Nearer',
          'Deeper',
          'Delete',
        ]),
      );
      await screen.press('Nearer');
      expect(screen.offsetOf('two')[2], -.01);
      await screen.tap(screen.of('two'), button: 2);
      await screen.press('Delete');
      expect(screen.store.menu.components, hasLength(2));
      screen.expectText('Deleted two');
      expect(screen.session.ui.part, PartRef.document);
    });

    test('randomizes what has something to vary', () async {
      final ScreenDriver screen = await openMenu(
        json: menuOf(<Object?>[
          button('one', -2, 1),
          <String, Object?>{
            'id': 'far',
            'offset': <num>[2, -1, 0],
            'data': <String, Object?>{'type': 'slider', 'min': 0, 'max': 1},
          },
        ]),
      );
      final Object? before = screen.file('components[0].data');
      await screen.tap(screen.of('one'), button: 2);
      await screen.press('Randomize');
      expect(screen.file('components[0].data'), isNot(before));
      expect(screen.file('components[0].data.type'), 'button');
      expect(screen.file('components[0].offset'), <num>[-2, 1, 0]);
      await screen.undo();
      expect(screen.file('components[0].data'), before);
      await screen.tap(screen.of('far'), button: 2);
      expect(screen.menuItems, contains('Duplicate'));
      expect(screen.menuItems, isNot(contains('Randomize')));
    });

    test('on a group aligns and distributes', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      screen.page.run(screen.store.selectAll);
      await screen.settle();
      await screen.tap(screen.of('two'), button: 2);
      expect(screen.store.selectionIds, hasLength(3));
      expect(screen.menuItems, containsAll(<String>['Align', 'Distribute']));
      await screen.press('Align');
      await screen.press('Align left edges');
      expect(screen.offsetOf('two')[0], screen.offsetOf('one')[0]);
      expect(screen.offsetOf('three')[0], screen.offsetOf('one')[0]);
      expect(screen.steps, 1);
    });

    test('on free space adds there', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.tap(screen.at(1, 1.02), button: 2);
      expect(
        screen.menuItems,
        containsAll(<String>[
          'Text decoration',
          'Image or GIF',
          'Pixelated player head',
          'Living entity',
          'Item',
          'Block',
          'Interactive button',
          'Conditional toggle',
          'Select all',
        ]),
      );
      await screen.press('Interactive button');
      final HuiComponent added = screen.store.menu.components.last;
      expect(added.data, isA<HuiButtonData>());
      expect(screen.offsetOf(added.id), <double>[1, 1, 0]);
      expect(screen.session.ui.part, PartRef('components', added.id));
    });

    test('the menu key asks at the chosen component', () async {
      final ScreenDriver screen = await openMenu(json: threeButtons);
      await screen.tap(screen.of('three'));
      screen.page.run(
        () =>
            screen.input(canvas).onMenu!(const StagePoint(400, 300, button: 2)),
      );
      await screen.settle();
      expect(screen.menuItems, contains('Duplicate'));
      expect(screen.store.selectedId, 'three');
    });
  });

  test('everything works on the components of the open look', () async {
    final ScreenDriver screen = await openMenu(
      json: menuOf(
        <Object?>[button('one', -2, 1), button('two', 0, 0)],
        <String, Object?>{
          'variants': <Object?>[
            <String, Object?>{
              'id': 'night',
              'priority': 1,
              'when': 'true',
              'components': <Object?>[
                button('two', 1, 1),
                button('moon', -1, -1),
              ],
            },
          ],
        },
      ),
    );
    final Object? own = screen.file('components');
    screen.page.run(
      () => screen.session.ui.openPart(const PartRef('looks', 'night')),
    );
    await screen.settle();
    expect(screen.store.openLookId, 'night');
    await screen.pull(screen.of('two'), screen.on(1.5, .5));
    expect(screen.file('variants[0].components[0].offset'), <num>[1.5, .5, 0]);
    // A press on free space leaves the look open.
    await screen.tap(screen.at(0, 2));
    expect(screen.store.openLookId, 'night');
    expect(screen.session.ui.part, const PartRef('looks', 'night'));
    await screen.tap(screen.of('moon'), button: 2);
    await screen.press('Duplicate');
    await screen.tap(screen.of('two'), button: 2);
    await screen.press('Delete');
    expect(screen.file('variants[0].components'), hasLength(2));
    // The last press on the canvas: a random icon is not where a text was.
    final Object? moons = screen.file('variants[0].components');
    await screen.tap(screen.of('moon'), button: 2);
    await screen.press('Randomize');
    expect(screen.file('variants[0].components'), isNot(moons));
    expect(screen.store.openLookId, 'night');
    expect(screen.file('components'), own);
    screen.page.run(() => screen.session.ui.openPart(PartRef.document));
    await screen.settle();
    expect(screen.store.openLookId, isNull);
    screen.expectText('Closing');
  });

  test('an empty menu offers a button and the templates', () async {
    final ScreenDriver screen = await openMenu(json: menuOf(<Object?>[]));
    screen.expectText('This menu is empty');
    await screen.press('Start from a template');
    expect(screen.session.ui.dialog?.id, 'new-document');
    screen.page.run(() => screen.session.ui.close('new-document'));
    await screen.settle();
    await screen.press('Add a button');
    expect(screen.store.menu.components.single.data, isA<HuiButtonData>());
    expect(screen.shows('This menu is empty'), isFalse);
  });

  test('a locked menu can be looked at', () async {
    final ScreenDriver screen = await openMenu(
      json: <String, Object?>{...threeButtons, 'preset': 'missing'},
    );
    expect(screen.session.open!.locked, isTrue);
    await screen.pull(screen.of('two'), screen.on(.5, .5));
    expect(screen.offsetOf('two'), <double>[0, 0, 0]);
    expect(screen.store.selectionIds, <String>{'two'});
    await screen.tap(screen.of('two'), button: 2);
    expect(screen.menuItems, isNot(contains('Delete')));
    expect(screen.menuItems, contains('Copy JSON'));
  });

  test('a second press that moves is a drag', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons, width: 900);
    await screen.tap(screen.of('two'));
    await screen.pull(screen.of('two'), screen.on(.5, .5), presses: 2);
    expect(screen.offsetOf('two'), <double>[.5, .5, 0]);
    expect(screen.session.ui.dockShown, isFalse);
  });

  test('a double press opens the settings, where the dock covers', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons, width: 900);
    expect(screen.session.ui.dockShown, isFalse);
    await screen.tap(screen.of('two'), presses: 2);
    expect(screen.session.ui.dockShown, isTrue);
    expect(screen.session.ui.dockPage, EditorUi.propertiesPage);
  });
}
