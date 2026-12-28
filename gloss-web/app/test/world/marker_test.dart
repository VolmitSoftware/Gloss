import 'dart:math' as math;

import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/hotbar.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/mesh_reading.dart';
import '../support/screen_driver.dart';
import 'world_reading.dart';

Future<ScreenDriver> _open({
  double width = 1440,
  bool touch = false,
  EditorMode? mode,
}) => openKind(WorkspaceDocKind.marker, width: width, touch: touch, mode: mode);

const String _label = 'marker/label', _beam = 'marker/beam';

double _scaleOf(ScreenDriver screen) =>
    screen.written(_label)!.transform!.apply(const Vector3(1, 0, 0)).x;

/// What the beam covers.
Bounds3 _boxOf(Figure beam) {
  final FigurePart part = beam.parts.first;
  final List<Vector3> corners = <Vector3>[
    for (final List<MeshCorner> quad in quadsOf(part.mesh))
      for (final MeshCorner corner in quad)
        (beam.place * part.matrix).apply(corner.place),
  ];
  Vector3 edge(double Function(double, double) of) => corners.reduce(
    (Vector3 a, Vector3 b) => Vector3(of(a.x, b.x), of(a.y, b.y), of(a.z, b.z)),
  );
  return Bounds3(edge(math.min), edge(math.max));
}

HudHotbar _hotbar(ScreenDriver screen) =>
    screen.page.widgets<HudView>().first.now().hotbar!;

void main() {
  test('label and beam stand at the anchor', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    expect(screen.lines(_label), <String>['Waypoint']);
    final Vector3 anchor = screen.written(_label)!.place;
    // Its middle is on the anchor, so it goes as far down as up.
    Bounds3 beam = _boxOf(screen.figure(_beam)!);
    expect(beam.max.y - anchor.y, closeTo(24, .001));
    expect(anchor.y - beam.min.y, closeTo(24, .001));
    expect(beam.size.x, closeTo(.25, .001));

    await screen.press('Beam');
    await screen.edit('Height', '10');
    await screen.edit('Width', '1.5');
    await screen.edit('Glow color', '#00FF00');
    beam = _boxOf(screen.figure(_beam)!);
    expect(beam.max.y - anchor.y, closeTo(5, .001));
    expect(beam.size.z, closeTo(1.5, .001));
    expect(screen.figure(_beam)!.glow, 0x00FF00);
    await screen.edit('Height', '999');
    expect(screen.value('beam.height'), 10);

    await screen.write('beam.material', 'minecraft:no_such_block');
    // The list of the blocks may still be on its way.
    await screen.until(
      () => screen.shows('No entry is called "minecraft:no_such_block"'),
    );
    expect(screen.figure(_beam), isNull);
    screen.page.mustBeSound();
  });

  test('the distance sets the scale, and what hides the marker', () async {
    final ScreenDriver screen = await _open();
    final double plain = _scaleOf(screen);
    await screen.sample((Sample sample) => sample.distance = 32);
    await screen.pressGroup('Display style');
    await screen.edit('Distance scale', 'marker.distance / 16');
    expect(_scaleOf(screen), closeTo(plain * 2, 1e-6));
    // The server reads a text here and nothing else.
    await screen.edit('Distance scale', '3');
    expect(screen.value('distanceScale'), '3');
    expect(_scaleOf(screen), closeTo(plain * 3, 1e-6));
    await screen.edit('Distance scale', '');
    expect(screen.value('distanceScale'), isNull);

    await screen.edit('Label', '{{marker.distance}}');
    expect(screen.lines(_label), <String>['32']);
    expect(screen.world.marks.map((WorldMark it) => it.label), contains('32'));

    await screen.sample((Sample sample) => sample.distance = 2);
    expect(screen.shows('Hidden within 4 blocks'), isTrue);
    expect(screen.things.where((StageThing it) => it.key != 'person'), isEmpty);
    await screen.edit('Hide within', '1');
    expect(screen.lines(_label), <String>['2']);
    await screen.edit('Max distance', '80');
    await screen.sample((Sample sample) => sample.distance = 90);
    expect(screen.shows('Hidden beyond 80 blocks'), isTrue);
    await screen.edit('Max distance', '512');
    expect(screen.lines(_label), <String>['90']);
    // Far away only the text is sent.
    expect(screen.figure(_beam), isNull);
    await screen.write('audience.when', 'marker.distance < 50');
    expect(
      screen.shows('The viewer condition does not match this sample.'),
      isTrue,
    );
    await screen.undo();
    await screen.write('show', false);
    expect(
      screen.shows('The show condition is false for this sample.'),
      isTrue,
    );
  });

  test('an icon stands over the label', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    expect(screen.figure('marker/icon'), isNull);
    await screen.write('icon', <String, Object?>{
      'type': 'item',
      'item': 'compass',
      'count': 1,
    });
    double height() =>
        screen.figure('marker/icon')!.place.apply(Vector3.zero).y -
        screen.written(_label)!.place.y;
    final double before = height();
    expect(before, closeTo(.7, .001));
    // It goes up with the scale, and is drawn larger.
    await screen.write('distanceScale', '2');
    expect(height(), closeTo(1.4, .001));
    // Nothing to draw leaves the label alone.
    await screen.write('icon', <String, Object?>{'type': 'text', 'text': ''});
    expect(screen.lines(_label), isNotEmpty);
  });

  test('an anchor keeps its place while the type is another one', () async {
    final ScreenDriver screen = await _open();
    await screen.write('anchor.world', 'nether');
    // The first one is the view of the stage.
    screen.controls.lastWhere((PageFind it) => it.name == 'Player').tap();
    await screen.settle();
    expect(screen.value('anchor'), <String, Object?>{'player': ''});
    await screen.press('Position');
    expect(screen.value('anchor.world'), 'nether');
  });

  test('edge arrow, trail and lifetime are in Advanced', () async {
    final ScreenDriver screen = await _open();
    await screen.pressGroup('Edge arrow');
    await screen.edit('Arrow', '&c>');
    expect(screen.value('edge.arrow'), '&c>');
    await screen.pressGroup('Trail');
    await screen.edit('Maximum points', '300');
    expect(screen.value('trail.maxPoints'), 48);
    await screen.edit('Spacing', '.5');
    expect(screen.value('trail.spacing'), .5);

    final ScreenDriver simple = await _open(mode: EditorMode.simple);
    expect(simple.shows('Hide within'), isTrue);
    for (final String group in <String>['Edge arrow', 'Trail', 'Lifetime']) {
      expect(simple.shows(group), isFalse);
    }
  });

  test('a trail leads from the viewer to the marker', () async {
    final ScreenDriver screen = await _open();
    ParticleSource? trail() => screen.thing('marker/trail') as ParticleSource?;
    expect(trail(), isNull);
    await screen.press('Orbit');
    await screen.sample((Sample sample) => sample.distance = 20);
    await screen.write('trail', <String, Object?>{
      'enabled': true,
      'particle': 'minecraft:dust',
      'color': '#00FF00',
      'spacing': 4,
      'maxPoints': 48,
    });
    List<ParticleBirth> points() => trail()!.births(0);
    double left() =>
        (points().last.place - screen.written(_label)!.place).length;
    // 20 blocks in steps of four, one for the start and one for the rest.
    expect(points(), hasLength(7));
    expect(trail()!.type, 'minecraft:dust');
    expect(trail()!.look.colour, 0x00FF00);
    expect(left(), lessThan(.01));
    // The points are counted from the viewer, so few of them end before it.
    await screen.write('trail.maxPoints', 3);
    expect(points(), hasLength(3));
    expect(left(), greaterThan(10));
  });

  test('an arrow points to a marker that is out of sight', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.write('edge', <String, Object?>{
      'enabled': true,
      'margin': .8,
      'arrow': '&f>',
    });
    expect(screen.thing('marker/edge'), isNull);
    Future<void> turn(double yaw, double pitch) async {
      screen.page.run(() {
        screen.world.turnBy(yaw, pitch);
        screen.world.rig.advance(2);
      });
      await screen.see();
      await screen.write('label', 'Way $yaw $pitch');
    }

    // He looks to the right, so the marker is on the left.
    await turn(80, 0);
    expect(screen.lines('marker/edge'), <String>['>']);
    final Vector3 right = screen
        .written('marker/edge')!
        .transform!
        .apply(const Vector3(1, 0, 0));
    expect(right.x, lessThan(0));
    final Eye eye = screen.world.eye;
    double side() =>
        (screen.written('marker/edge')!.place - eye.place).dot(eye.right);
    final double left = side();
    expect(left, lessThan(-1));
    await screen.write('edge.margin', .4);
    expect(side(), greaterThan(left));
    await screen.write('edge.arrow', ' ');
    expect(screen.thing('marker/edge'), isNull);
  });

  test('its dot takes the place of the experience', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    expect(_hotbar(screen).dots, isNull);
    await screen.press('Locator bar');
    await screen.write('color', '#3366FF');
    final HudDot dot = _hotbar(screen).dots!.single;
    expect(dot.color, 0x3366FF);
    expect(dot.angle, closeTo(0, 5));
    await screen.write('show', false);
    expect(_hotbar(screen).dots, isEmpty);
  });

  test('a press on the ground walks there', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    final Vector3 before = screen.world.walk.feet;
    await screen.pressAt(480, 600);
    expect(screen.world.walk.wanted, isNotNull);
    screen.page.run(() => screen.world.walk.advance(1));
    expect((screen.world.walk.feet - before).length, greaterThan(.5));
  });

  test('a press on the label shows its row, but not while he plays', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.pressOn(_label);
    expect(screen.session.ui.reveal, isNull);
    await screen.press('Orbit');
    await screen.see();
    await screen.pressOn(_label);
    expect(screen.session.ui.reveal?.path.text, 'label');
  });

  test('after its lifetime it is gone', () async {
    final ScreenDriver screen = await _open();
    expect(screen.session.playback.length, isNull);
    await screen.write('lifetimeTicks', 60);
    expect(screen.session.playback.length, 60);
    await screen.seek(59);
    expect(screen.thing(_label), isNotNull);
    await screen.seek(60);
    expect(screen.thing(_label), isNull);
    expect(screen.shows('Hidden by "Lifetime".'), isTrue);
  });

  group('handles', () {
    Future<void> hover(ScreenDriver screen, String key) async {
      await screen.see();
      final ScreenPoint at = screen.world.seen!.find(key)!.corners!.first;
      screen.page.run(
        () => screen.world.pointer = StagePoint(at.x + 1, at.y + 1),
      );
      await screen.settle();
      await screen.see();
    }

    test('stand on what is pointed at, and change with a drag', () async {
      final ScreenDriver screen = await _open();
      await screen.press('Orbit');
      await screen.write('beam.height', 4);
      await screen.see();
      expect(screen.thing('marker/beam-height'), isNull);
      await hover(screen, _label);
      final StageLines top = screen.thing('marker/beam-height')! as StageLines;
      final ScreenPoint at = screen.world.seen!.locate(
        Vector3(top.ends[0], top.ends[1], top.ends[2]),
      )!;
      screen.page.run(() {
        final WorldHold hold = screen.world.onHold!(StagePoint(at.x, at.y))!;
        hold.move(StagePoint(at.x, at.y - 40));
        hold.end(keeps: true);
      });
      await screen.settle();
      expect(screen.value('beam.height')! as num, greaterThan(4));
      await screen.undo();
      expect(screen.value('beam.height'), 4);
    });

    test('a range is a ring while its group is open', () async {
      final ScreenDriver screen = await _open();
      await screen.press('Orbit');
      expect(screen.thing('marker/hide-within'), isNull);
      await screen.pressGroup('Range');
      await screen.pressGroup('Range');
      expect(screen.thing('marker/hide-within'), isNotNull);
      // Nobody sees one of 256 blocks.
      expect(screen.thing('marker/max-distance'), isNull);
    });

    test('the window of the arrow shows with its group', () async {
      final ScreenDriver screen = await _open();
      await screen.see();
      await screen.write('edge.enabled', true);
      expect(screen.thing('marker/window'), isNull);
      await screen.pressGroup('Edge arrow');
      expect(screen.thing('marker/window'), isNotNull);
      expect(screen.thing('marker/margin'), isNotNull);
    });
  });

  test('on a phone', () async {
    final ScreenDriver screen = await _open(width: 390, touch: true);
    await screen.press('Properties');
    await screen.edit('Label', 'Home');
    expect(screen.value('label'), 'Home');
    await screen.press('Locator bar');
    expect(screen.value('waypoint'), isTrue);
    screen.page.mustBeSound();
  });
}
