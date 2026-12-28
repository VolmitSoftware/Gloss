import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/logic/canvas_scene.dart';
import 'package:gloss_editor/logic/canvas_tags.dart';
import 'package:gloss_editor/services/catalogs.dart';
import 'package:gloss_editor/stage/world_corners.dart';
import 'package:gloss_editor/state/editor_store.dart' show StoreSelection;
import 'package:test/test.dart';

import '../support/recording_brush.dart';
import '../support/screen_driver.dart';
import '../world/world_reading.dart' hide openKind;
import 'menus_screen.dart';

typedef _Tag = ({String text, String color, TagBox box});

/// What the canvas puts on the screen, read from its calls.
void main() {
  final Object? delivered = jsonDecode(
    File('test/fixtures/menus/blank-hologram.json').readAsStringSync(),
  );
  final Map<String, Object?> crowded = menuOf(<Object?>[
    for (int at = 0; at < 6; at++)
      button('part-$at', at * .3 - .8, at.isEven ? 0 : .1, text: 'Part $at'),
  ]);
  final Map<String, Object?> mixed = menuOf(<Object?>[
    button('back', 0, 1, z: 1, text: 'Behind'),
    button('front', 0, -1, text: 'Before'),
    <String, Object?>{
      'id': 'pages',
      'offset': <num>[0, 0, 0],
      'data': <String, Object?>{
        'type': 'tabs',
        'var': 'page',
        'tabs': <Object?>[
          <String, Object?>{'id': 'home', 'label': 'Home'},
          <String, Object?>{'id': 'warps', 'label': 'Warps'},
        ],
      },
    },
    <String, Object?>{
      'id': 'stone',
      'offset': <num>[2, 0, 0],
      'data': <String, Object?>{
        'type': 'decoration',
        'icon': <String, Object?>{
          'type': 'item',
          'item': 'minecraft:stone',
          'count': 12,
        },
      },
    },
  ]);

  final Map<String, Object?> many = menuOf(<Object?>[
    <String, Object?>{
      'id': 'goods',
      'offset': <num>[0, 0, .25],
      'data': <String, Object?>{
        'type': 'list',
        'var': 'good',
        'source': '[1, 2, 3, 4, 5, 6, 7, 8, 9]',
        'pageSize': 4,
        'flow': <String, Object?>{'columns': 2, 'spacingX': 2},
        'template': <String, Object?>{
          'type': 'button',
          'icon': <String, Object?>{'type': 'text', 'text': 'Good'},
        },
      },
    },
  ]);

  for (final (String name, Object? json, List<String> words)
      in <(String, Object?, List<String>)>[
        (
          'the menu of a new server',
          delivered,
          <String>['Edit menus/default.json'],
        ),
        ('a crowded menu', crowded, <String>['Part 0', 'Part 5']),
        ('a menu of all kinds', mixed, <String>['Behind', 'Home', '12']),
      ]) {
    for (final double width in <double>[1440, 390]) {
      test('$name at ${width.round()} pixels', () async {
        final ScreenDriver screen = await openMenu(json: json, width: width);
        final RecordingBrush brush = screen.paint(
          canvas,
          width: width == 390 ? 390 : 800,
          height: 600,
        );
        expect(brush.depth, 0);
        final String all = <String>[
          for (final StageThing it in screen.all('menu/'))
            if (it is WorldText) ...screen.lines(it.key),
        ].join('\n');
        for (final String word in words) {
          expect(all, contains(word));
        }
        final List<_Tag> tags = _tagsOf(brush);
        for (final _Tag tag in tags) {
          for (final _Tag other in tags) {
            expect(
              identical(tag, other) || !tag.box.overlaps(other.box),
              isTrue,
              reason: '"${tag.text}" covers "${other.text}"',
            );
          }
        }
      });
    }
  }

  test('what is nearer stands nearer', () async {
    final ScreenDriver screen = await openMenu(json: mixed);
    expect(
      screen.written('menu/front')!.place.z,
      greaterThan(screen.written('menu/back')!.place.z),
    );
  });

  test('the frame of a component lies around what the world draws', () async {
    final ScreenDriver screen = await openMenu(json: mixed);
    await screen.see(width: 800, height: 600);
    final RecordingBrush brush = screen.paint(canvas, width: 800, height: 600);
    await screen.see(width: 800, height: 600);
    final CanvasScene scene = buildCanvasScene(
      menu: screen.store.menu,
      uiScale: 1,
      trueRender: false,
      togglePreview: (_) => true,
      textCache: McTextCache(),
    );
    for (final String id in <String>['front', 'stone']) {
      final CanvasItem item = scene.byId(id)!;
      double top = double.infinity, bottom = double.negativeInfinity;
      for (final ScreenPoint corner in screen.world.seen!.cornersOf(
        'menu/$id',
      )!) {
        top = math.min(top, corner.y);
        bottom = math.max(bottom, corner.y);
      }
      expect(
        brush.sy(item.outline.y),
        closeTo((top + bottom) / 2, 4),
        reason: id,
      );
    }
  });

  test(
    'a list names itself once, with its depth and its lost entries',
    () async {
      final ScreenDriver screen = await openMenu(json: many);
      expect(screen.all('menu/goods'), hasLength(4));
      screen.page.run(() => screen.store.select('goods'));
      await screen.settle();
      final Iterable<_Tag> named = _tagsOf(screen.drawn)
          .where((_Tag tag) => tag.text.startsWith('goods'));
      expect(named.single.text, 'goods   z +0.25   4 of 9');
      screen.page.run(() => screen.store.select(null));
      await screen.settle();
      expect(
        _tagsOf(screen.drawn).map((_Tag tag) => tag.text),
        contains('goods'),
      );
    },
  );

  test('a chosen component keeps its name in a crowd', () async {
    final ScreenDriver screen = await openMenu(json: crowded);
    screen.page.run(() => screen.store.select('part-3'));
    await screen.settle();
    final RecordingBrush brush = screen.drawn;
    final _Tag chosen = _tagsOf(brush)
        .singleWhere((_Tag tag) => tag.text == 'part-3');
    expect(chosen.color, brush.palette.selection);
    for (final _Tag tag in _tagsOf(brush)) {
      if (identical(tag, chosen) || tag.text == 'part-3') continue;
      expect(tag.box.overlaps(chosen.box), isFalse, reason: tag.text);
    }
  });

  test('the switches of the view take their lines away', () async {
    final ScreenDriver screen = await openMenu(json: crowded);
    List<String> tags() => <String>[
      for (final _Tag tag in _tagsOf(screen.drawn)) tag.text,
    ];
    expect(tags(), isNot(contains('part-0')));
    await screen.press('View');
    await screen.press('Names');
    expect(tags(), contains('part-0'));

    int frames() => screen.drawn.of('strokeRect').length;
    final int before = frames();
    if (screen.menuItems.isEmpty) await screen.press('View');
    await screen.press('Hitboxes');
    expect(frames(), before + 6);
  });

  test('an item has its picture with and without "minecraft:"', () {
    final HuiCatalogs catalogs = HuiCatalogs.build(
      materials: const <MaterialEntry>[MaterialEntry('stone', 'stone.png')],
      sounds: const <String>[],
      loaded: true,
    );
    expect(catalogs.textureFor('stone'), 'stone.png');
    expect(catalogs.textureFor('minecraft:Stone'), 'stone.png');
    expect(catalogs.textureFor('other:stone'), isNull);
  });
}

/// A tag is a box with round corners and its words right after.
List<_Tag> _tagsOf(RecordingBrush brush) {
  final List<_Tag> tags = <_Tag>[];
  List<String>? box;
  for (final String call in brush.calls) {
    if (call.startsWith('roundedRect ')) {
      box = call.split(' ');
    } else if (box != null && call.startsWith('text ')) {
      final List<String> words = call.split(' ');
      final String said = words.skip(3).join(' ');
      final int cut = said.startsWith('rgb')
          ? said.indexOf(')') + 1
          : said.indexOf(' ');
      tags.add((
        text: said.substring(cut).trim(),
        color: said.substring(0, cut),
        box: TagBox(
          left: double.parse(box[1]),
          top: double.parse(box[2]),
          width: double.parse(box[3]),
          height: double.parse(box[4]),
        ),
      ));
      box = null;
    }
  }
  return tags;
}
