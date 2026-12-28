import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;
import 'package:gloss_editor/logic/canvas_scene.dart';
import 'package:gloss_editor/kinds/menu/component_grips.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'menus_screen.dart';

Map<String, Object?> _part(String id, Map<String, Object?> data) =>
    <String, Object?>{
      'id': id,
      'offset': <num>[0, 0, 0],
      'data': data,
    };

final Map<String, Object?> _slider = _part('speed', <String, Object?>{
  'type': 'slider',
  'var': 'speed',
  'label': 'Speed',
  'width': 2,
});

final Map<String, Object?> _tabs = _part('pages', <String, Object?>{
  'type': 'tabs',
  'var': 'page',
  'spacing': 1,
  'tabs': <Object?>[
    for (final String id in <String>['a', 'b', 'c'])
      <String, Object?>{'id': id, 'label': id},
  ],
});

final Map<String, Object?> _list = _part('goods', <String, Object?>{
  'type': 'list',
  'var': 'good',
  'source': '[1, 2, 3, 4, 5, 6]',
  'flow': <String, Object?>{'columns': 3, 'spacingX': 1, 'spacingY': .5},
  'template': <String, Object?>{
    'type': 'button',
    'icon': <String, Object?>{'type': 'text', 'text': 'Good'},
  },
});

final Map<String, Object?> _boxed = button(
  'one',
  0,
  0,
  hitbox: <String, Object?>{'width': 1, 'height': .5},
);

extension on ScreenDriver {
  List<ComponentGrip> get grips => componentGrips(
    buildCanvasScene(
      menu: store.menu,
      components: store.lookComponents,
      uiScale: store.previewUiScale,
      trueRender: store.trueRender,
      togglePreview: store.togglePreviewFor,
      textCache: McTextCache(),
    ),
    store.selected!,
    pixels: view.pixelsPerBlock,
  );

  Spot spotOf(String name) {
    final ComponentGrip grip = grips.singleWhere(
      (ComponentGrip each) => each.name == name,
    );
    final double x = view.worldToScreen(grip.at.x, grip.at.y).x;
    final double y = view.worldToScreen(grip.at.x, grip.at.y).y;
    return (x: x + grip.aside.$1, y: y + grip.aside.$2);
  }

  /// Pulls the square [name] by blocks.
  Future<void> grab(
    String name,
    double x,
    double y, {
    bool shift = false,
    bool alt = false,
    bool letGo = true,
  }) {
    final Spot from = spotOf(name);
    final double block = view.pixelsPerBlock;
    return pull(
      from,
      (x: from.x + x * block, y: from.y - y * block),
      shift: shift,
      alt: alt,
      letGo: letGo,
    );
  }

  Object? data(String path) => file('components[0].data.$path');
}

/// The menu with one component, which is chosen.
Future<ScreenDriver> _open(Map<String, Object?> component) async {
  final ScreenDriver screen = await openMenu(
    json: menuOf(<Object?>[component]),
  );
  screen.page.run(
    () => screen.store
      ..select('${component['id']}')
      ..gridSize = .05,
  );
  await screen.settle();
  return screen;
}

/// The numbers that the squares of a chosen component change.
void main() {
  test('the box of a button grows on both sides, in one step', () async {
    final ScreenDriver screen = await _open(_boxed);
    await screen.grab('box 1 0', .25, .4);
    expect(screen.data('hitbox.width'), 1.5);
    expect(screen.data('hitbox.height'), .5);
    expect(screen.steps, 1);
    await screen.grab('box -1 1', -.1, .1);
    expect(screen.data('hitbox.width'), 1.7);
    expect(screen.data('hitbox.height'), .7);
    expect(screen.store.selectedId, 'one');
    await screen.undo();
    await screen.undo();
    expect(screen.data('hitbox.width'), 1);
  });

  test('a box of its own size begins with the one of the icon', () async {
    final ScreenDriver screen = await _open(button('one', 0, 0));
    await screen.grab('box 0 1', 0, .2);
    expect(screen.data('hitbox.width'), closeTo(.775, .03));
    expect(screen.data('hitbox.height'), closeTo(.6, .03));
  });

  test('Alt moves the box away from its button', () async {
    final ScreenDriver screen = await _open(_boxed);
    await screen.grab('box 1 1', .5, .3, alt: true);
    expect(screen.data('hitbox.offset'), <num>[.5, .3, 0]);
    expect(screen.data('hitbox.width'), 1);
    expect(screen.store.menu.components, hasLength(1));
    expect(screen.offsetOf('one'), <double>[0, 0, 0]);
  });

  test('Escape gives the number back', () async {
    final ScreenDriver screen = await _open(_boxed);
    await screen.grab('box 1 0', .5, 0, letGo: false);
    expect(screen.data('hitbox.width'), 2);
    screen.page.run(
      () => screen.input(canvas).onKey!(const KeyPress(BoxKey.escape)),
    );
    await screen.settle();
    expect(screen.data('hitbox.width'), 1);
    expect(screen.steps, 0);
  });

  test('a slider, tabs and a list have squares for their lengths', () async {
    ScreenDriver screen = await _open(_slider);
    await screen.grab('left', -.25, 0);
    expect(screen.data('width'), 2.5);

    screen = await _open(_tabs);
    await screen.grab('spacing', .5, 0);
    expect(screen.data('spacing'), 1.5);

    screen = await _open(_list);
    await screen.grab('spacingX', .5, 0);
    expect(screen.data('flow.spacingX'), 1.5);
    await screen.grab('spacingY', 0, -.25);
    expect(screen.data('flow.spacingY'), .75);
    await screen.grab('columns', -1.6, 0);
    expect(screen.data('flow.columns'), 2);
    expect(screen.steps, 3);
  });

  test('an icon keeps its shape while it grows, and not with Shift', () async {
    final ScreenDriver screen = await _open(button('one', 0, 0, text: 'Press'));
    final double wide =
        screen.grips
            .singleWhere((ComponentGrip grip) => grip.name == 'scale')
            .at
            .x *
        2;
    await screen.grab('scale', wide / 2, .1);
    expect(screen.data('icon.style.scaleX'), closeTo(2, .15));
    expect(screen.data('icon.style.scaleY'), screen.data('icon.style.scaleX'));
    await screen.undo();
    await screen.grab('scale', wide / 2, 0, shift: true);
    expect(screen.data('icon.style.scaleX'), closeTo(2, .1));
    expect(screen.data('icon.style.scaleY') ?? 1, 1);
  });

  test('a text breaks where its right end is pulled to', () async {
    final ScreenDriver screen = await _open(
      button('one', 0, 0, text: 'several words in a line'),
    );
    await screen.grab('lineWidth', -.6, 0);
    expect(screen.data('icon.style.lineWidth'), inInclusiveRange(40, 90));
  });

  test('the menu moves by its middle', () async {
    final ScreenDriver screen = await openMenu(
      json: menuOf(<Object?>[button('one', 2, 1)]),
    );
    await screen.pull(screen.at(0, 0), screen.at(.5, -.5));
    expect(screen.file('offset'), <num>[.5, 1.2, 2.5]);
    expect(screen.steps, 1);
  });

  test('the squares show for one component and not while it moves', () async {
    final ScreenDriver screen = await openMenu(json: threeButtons);
    int squares() => screen.drawn.of('fillRect').length;
    final int none = squares();
    await screen.tap(screen.of('two'));
    expect(squares(), greaterThan(none + 4));
    await screen.tap(screen.of('one'), shift: true);
    expect(squares(), lessThan(none + 4));
  });
}
