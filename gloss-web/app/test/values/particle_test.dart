import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const String _layer = 'particleLayers[0]';

Future<ScreenDriver> _open([
  List<Object?> layers = const <Object?>[],
  Set<String> never = const <String>{},
]) => openRows(
  WorkspaceDocKind.menu,
  <RowSpec>[
    ParticleRows(
      const JsonPath('particleLayers'),
      const Words('Particle layers'),
      never: never,
    ),
  ],
  json: <String, Object?>{
    'particleLayers': layers,
    'components': <Object?>[
      for (final String id in const <String>['buy', 'sell'])
        <String, Object?>{
          'id': id,
          'offset': <Object?>[0, 0, 0],
          'data': <String, Object?>{'type': 'decoration'},
        },
    ],
  },
);

void main() {
  test('a new layer opens, and a copy has an id of its own', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Add particle layer');
    expect(screen.value('$_layer.id'), 'particle-1');
    await screen.edit('Id', 'glow');
    await screen.press('More, 1. glow dust, Frame outline');
    await screen.press('Duplicate');
    expect(screen.value('particleLayers[1].id'), 'glow-2');
    screen.page.mustBeSound();
  });

  test('a target has only the name that belongs to it', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Add particle layer');
    await screen.choose('Target', 'Named text span');
    expect(screen.value('$_layer.target.name'), 'highlight');
    expect(screen.shows('<particles:highlight>text</particles>'), isTrue);
    await screen.choose('Target', 'Component');
    expect(screen.isWritten('$_layer.target.name'), isFalse);
    expect(screen.value('$_layer.target.component'), 'buy');
    await screen.focus('Component id');
    await screen.key('ArrowDown');
    await screen.key('ArrowDown');
    await screen.key('Enter');
    expect(screen.value('$_layer.target.component'), 'sell');
    await screen.choose('Target', 'Text line');
    expect(screen.value('$_layer.target.line'), 1);
  });

  test('a target that the server ignores is not offered', () async {
    final ScreenDriver screen = await _open(const <Object?>[], <String>{
      'label',
      'model',
    });
    await screen.press('Add particle layer');
    await screen.press('Target');
    expect(screen.shows('Text line'), isTrue);
    expect(screen.shows('Label'), isFalse);
    expect(screen.shows('Model'), isFalse);
  });

  test('a polyline keeps two points', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Add particle layer');
    await screen.choose('Shape', 'Polyline');
    expect(screen.value('$_layer.geometry.points'), hasLength(2));
    expect(screen.control('Delete 1. 0, 0, 0'), isNull);
    await screen.press('Add point');
    expect(screen.value('$_layer.geometry.points[2]'), <Object?>[1, 0, 0]);
    await screen.edit('Position Y', '2');
    expect(screen.value('$_layer.geometry.points[2]'), <Object?>[1, 2, 0]);
    await screen.press('Delete 1. 0, 0, 0');
    expect(screen.value('$_layer.geometry.points'), hasLength(2));
  });

  test('a measure is automatic or a number', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Add particle layer');
    await screen.choose('Shape', 'Cuboid');
    await screen.press('Depth, Automatic');
    expect(screen.value('$_layer.geometry.depth'), 1);
    await screen.edit('Depth', '2.5');
    expect(screen.value('$_layer.geometry.depth'), 2.5);
    await screen.press('Depth, Automatic');
    expect(screen.isWritten('$_layer.geometry.depth'), isFalse);
  });

  test('colour and size go with the particle that has them', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Add particle layer');
    await screen.edit('Size', '2');
    await screen.edit('Particle', 'trail');
    expect(screen.value('$_layer.particle.key'), 'minecraft:trail');
    expect(screen.isWritten('$_layer.particle.size'), isFalse);
    await screen.edit('Duration', '40');
    expect(screen.value('$_layer.particle.durationTicks'), 40);
    await screen.edit('Particle', 'heart');
    expect(screen.isWritten('$_layer.particle.color'), isFalse);
    expect(screen.control('Duration'), isNull);
  });

  test('the rare settings are folded', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Add particle layer');
    expect(screen.control('Seed'), isNull);
    await screen.press('More');
    await screen.edit('Seed', '7');
    expect(screen.value('$_layer.emission.seed'), 7);
  });
}
