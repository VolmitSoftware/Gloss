import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/model/particle_layer.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'world_reading.dart';

Map<String, Object?> _layer(
  Map<String, Object?> geometry, {
  Map<String, Object?> particle = const <String, Object?>{
    'key': 'minecraft:dust',
  },
}) {
  final Map<String, Object?> plain = GlossParticleLayer(id: 'sparks').toJson();
  return <String, Object?>{
    ...plain,
    'geometry': <String, Object?>{'padding': 0, 'spacing': .15, ...geometry},
    'particle': <String, Object?>{'color': '#ffffff', 'count': 1, ...particle},
  };
}

/// The stage stands with the layer open.
Future<ScreenDriver> _open(Map<String, Object?> layer) async {
  final ScreenDriver screen = await openKind(
    WorkspaceDocKind.hologram,
    stands: true,
  );
  await screen.write('particleLayers', <Object?>[layer]);
  await screen.see();
  expect(screen.all('hologram/layer/'), isEmpty);
  await screen.pressGroup('Particle layers');
  await screen.press(
    screen.controls
        .map((PageFind control) => control.name)
        .firstWhere((String name) => name.startsWith('1. sparks')),
  );
  return screen;
}

double _number(ScreenDriver screen, String path, [int? at]) {
  final Object? value = screen.value('particleLayers[0].$path');
  return (at == null ? value! as num : (value! as List<Object?>)[at]! as num)
      .toDouble();
}

void main() {
  test('the ends of a line are pulled, and lie in the plane', () async {
    final ScreenDriver screen = await _open(
      _layer(<String, Object?>{
        'type': 'line',
        'from': <num>[-.5, 0, 0],
        'to': <num>[.5, 0, 0],
        'spacing': .2,
      }),
    );
    await screen.pull('hologram/layer/to', x: 40, y: -40);
    expect(_number(screen, 'geometry.to', 0), greaterThan(.5));
    expect(_number(screen, 'geometry.to', 1), greaterThan(0));
    expect(_number(screen, 'geometry.to', 2), closeTo(0, .011));
    expect(_number(screen, 'geometry.from', 0), -.5);
    await screen.undo();
    expect(_number(screen, 'geometry.to', 0), .5);
    expect(screen.thing('hologram/layer/padding'), isNull);
  });

  test('a polyline has a handle for every point', () async {
    final ScreenDriver screen = await _open(
      _layer(<String, Object?>{
        'type': 'polyline',
        'points': <Object?>[
          <num>[-.5, 0, 0],
          <num>[0, .5, 0],
          <num>[.5, 0, 0],
        ],
      }),
    );
    expect(screen.all('hologram/layer/point-'), hasLength(3));
    await screen.pull('hologram/layer/point-1', y: -40);
    expect(_number(screen, 'geometry.points[1]', 1), greaterThan(.5));
  });

  test('room, distance, place and travel', () async {
    final ScreenDriver screen = await _open(
      _layer(
        <String, Object?>{'type': 'outline', 'padding': .1, 'spacing': .2},
        particle: <String, Object?>{
          'key': 'minecraft:trail',
          'travel': <num>[0, .5, 0],
          'durationTicks': 20,
        },
      ),
    );
    await screen.pull('hologram/layer/padding', x: 30);
    expect(_number(screen, 'geometry.padding'), greaterThan(.1));
    await screen.undo();
    await screen.pull('hologram/layer/spacing', x: 30);
    expect(_number(screen, 'geometry.spacing'), greaterThan(.2));
    await screen.undo();
    await screen.pull('hologram/layer/offset', y: -30);
    expect(_number(screen, 'placement.offset', 1), greaterThan(0));
    await screen.undo();
    await screen.pull('hologram/layer/travel', y: -30);
    expect(_number(screen, 'particle.travel', 1), greaterThan(.5));
  });
}
