/// What a stage hears of the pointer: where the player looks, what he presses
/// beside the things, what he drags, and his own screen.
library;

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress, PlatformSlot;
import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/property_context.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/window.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/stage_situation.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_shot.dart';
import 'package:gloss_editor/stage/world_stage.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/undo_stack.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'one_stage.dart';
import 'world_reading.dart';

const Bounds3 _room = Bounds3(Vector3(-1, 0, 0), Vector3(2, 2, 1));

/// A line that stands upright in the middle of [_room].
final StageLines _line = StageLines.path('line', const <Vector3>[
  Vector3(.5, .5, .5),
  Vector3(.5, 1.5, .5),
]);

final class _Chest implements HudWindow {
  const _Chest();

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => false;
  @override
  void lay(HudSheet sheet) =>
      sheet.spots.add(const HudSpot('slot', 10, 10, 20, 20));
  @override
  Iterable<String> get spoken => const <String>['Chest'];
}

/// Notes everything that the stage of a marker is told.
final class _Told {
  _Told({
    this.followsAim = false,
    this.asPlayer = false,
    this.hasScreen = false,
    this.grips = false,
    this.holds = false,
    this.onPressed = true,
    this.meets = true,
  });

  final bool followsAim, asPlayer, hasScreen, grips, holds, onPressed, meets;

  final List<Ray3?> aims = <Ray3?>[];
  final List<(Ray3, WorldPress)> presses = <(Ray3, WorldPress)>[];
  final List<(Ray3, bool)> pulls = <(Ray3, bool)>[];
  final List<HudPress> screen = <HudPress>[];
  final List<HudPress> drags = <HudPress>[];
  final List<double> scrolls = <double>[];
  int ends = 0;
  HudState hud = const HudState();
  late PropertyContext part;

  static const JsonPath range = JsonPath('maxDistance');

  Future<ScreenDriver> open() async {
    final ScreenDriver driver = await openStage(WorkspaceDocKind.marker, (
      PropertyContext part,
    ) {
      this.part = part;
      return WorldStage(
        part: part,
        label: 'test',
        followsAim: followsAim,
        asPlayer: asPlayer,
        home: (StageSituation _) => const WorldHome(_room, side: 0, down: 0),
        screen: hasScreen ? (StageSituation _) => hud : null,
        onScreen: hasScreen ? screen.add : null,
        onScreenDrag: drags.add,
        onScreenRelease: () => ends++,
        onScreenScroll: (HudPress _, double way) => scrolls.add(way),
        draw: (StageSituation now) {
          aims.add(now.aim);
          return WorldShot(
            things: <StageThing>[_line],
            holds: holds,
            meets: (Ray3 _) => meets,
            onPress: onPressed
                ? (Ray3 ray, WorldPress press) => presses.add((ray, press))
                : null,
            grips: grips
                ? <String, WorldGrip>{
                    'line': WorldGrip(
                      onDrag: (Ray3 ray, bool shift) {
                        pulls.add((ray, shift));
                        part.document.write(
                          part.root.join(range),
                          20 + pulls.length,
                          step: 'change range',
                        );
                      },
                      onEnd: () => ends++,
                    ),
                  }
                : const <String, WorldGrip>{},
          );
        },
      );
    });
    await driver.see();
    await driver.seek(0);
    aims.clear();
    return driver;
  }
}

extension _Hand on ScreenDriver {
  Future<void> _does(void Function(StageInput input) what) async {
    page.run(() => what(input('test')));
    await settle();
  }

  Future<void> hover(double x, double y) =>
      _does((StageInput input) => input.onHover!(StagePoint(x, y)));

  Future<void> away() => _does((StageInput input) => input.onLeave!());

  Future<void> down(double x, double y, {bool touch = false}) => _does(
    (StageInput input) => input.onPress!(StagePoint(x, y, touch: touch)),
  );

  Future<void> move(
    double x,
    double y, {
    bool touch = false,
    bool shift = false,
  }) => _does(
    (StageInput input) =>
        input.onMove!(StagePoint(x, y, touch: touch, shift: shift)),
  );

  Future<void> up(double x, double y) =>
      _does((StageInput input) => input.onRelease!(StagePoint(x, y)));

  Future<void> taken() => _does((StageInput input) => input.onRelease!(null));

  /// Lets him walk and turn his head for [seconds].
  Future<void> goOn([double seconds = 5]) async {
    page.run(() {
      for (double at = 0; at < seconds; at += .05) {
        world.rig.advance(.05);
      }
    });
    await see();
  }

  /// The keys go to the world, whatever lies over it.
  Future<void> held(Set<String> keys) async {
    page.run(() {
      page.widgets<PlatformSlot<WorldPicture>>().single.data.input.onDown!(
        keys,
      );
    });
    await settle();
  }

  Future<bool> hit(BoxKey key) async {
    bool used = false;
    await _does((StageInput input) => used = input.onKey!(KeyPress(key)));
    return used;
  }
}

/// How far [ray] passes from [place].
double _miss(Ray3 ray, Vector3 place) {
  final Vector3 way = place - ray.origin;
  final Vector3 along = ray.direction.normalized;
  return (way - along * way.dot(along)).length;
}

const Vector3 _middle = Vector3(.5, 1, .5);

void main() {
  group('the look of the player', () {
    test('goes through the pointer', () async {
      final _Told told = _Told(followsAim: true);
      final ScreenDriver screen = await told.open();
      await screen.hover(480, 320);
      expect(_miss(told.aims.last!, _middle), lessThan(.05));
      await screen.away();
      expect(told.aims.last, isNull);
    });

    test('goes through the middle of the view from his eyes', () async {
      final _Told told = _Told(followsAim: true, asPlayer: true);
      final ScreenDriver screen = await told.open();
      screen.page.run(() {
        screen.world.turnBy(20, 0);
        screen.world.rig.advance(1);
      });
      await screen.see();
      final Eye eye = screen.world.eye;
      expect(told.aims.last!.origin, eye.place);
      expect(told.aims.last!.direction, eye.forward);
      expect(_miss(told.aims.last!, _middle), greaterThan(.05));
    });

    test('draws nothing again for a stage that does not follow it', () async {
      final _Told told = _Told();
      final ScreenDriver screen = await told.open();
      await screen.hover(480, 320);
      expect(told.aims, isEmpty);
    });
  });

  group('a press beside the things', () {
    test('comes with the ray and the place on the ground', () async {
      final _Told told = _Told();
      final ScreenDriver screen = await told.open();
      await screen.pressAt(100, 600, second: true);
      final (Ray3 ray, WorldPress press) = told.presses.single;
      expect(press.at.y, closeTo(0, .3));
      expect(_miss(ray, press.at), lessThan(1e-6));
      expect(press.second, isTrue);
    });

    test('of a finger that stays is one of the second button', () async {
      final _Told told = _Told();
      final ScreenDriver screen = await told.open();
      await screen.down(100, 600, touch: true);
      await screen.wait(const Duration(milliseconds: 520));
      expect(told.presses.single.$2.second, isTrue);
      await screen.up(100, 600);
      expect(told.presses, hasLength(1));
    });

    test('comes from the sky as well', () async {
      final _Told told = _Told();
      final ScreenDriver screen = await told.open();
      await screen.pressAt(100, 5);
      expect(told.presses, hasLength(1));
    });
  });

  group('a handle', () {
    test('takes the drag that begins near it', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      final double yaw = screen.world.orbit.goalYaw;
      await screen.down(489, 320);
      await screen.move(529, 320, shift: true);
      expect(told.pulls, hasLength(1));
      expect(told.pulls.single.$2, isTrue);
      await screen.up(529, 320);
      expect(told.ends, 1);
      expect(screen.world.orbit.goalYaw, yaw);
      expect(told.presses, isEmpty);
    });

    test('goes on from its own place, not from the pointer', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      await screen.down(489, 320);
      await screen.move(499, 320);
      await screen.move(489, 320);
      expect(_miss(told.pulls.last.$1, _middle), lessThan(.05));
    });

    test('leaves a drag that begins elsewhere to the camera', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      final double yaw = screen.world.orbit.goalYaw;
      await screen.down(495, 320);
      await screen.move(540, 320);
      await screen.up(540, 320);
      expect(told.pulls, isEmpty);
      expect(screen.world.orbit.goalYaw, isNot(yaw));
    });

    test('is wider for a finger', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      await screen.down(500, 320, touch: true);
      await screen.move(540, 320, touch: true);
      expect(told.pulls, isNotEmpty);
      await screen.up(540, 320);
    });

    test('is a press while it is not moved', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      await screen.down(489, 320);
      await screen.up(490, 320);
      expect(told.pulls, isEmpty);
      expect(told.presses, hasLength(1));
    });

    test('makes one step of undo', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      final Object? before = screen.value('maxDistance');
      await screen.down(480, 320);
      for (double x = 490; x < 540; x += 10) {
        await screen.move(x, 320);
      }
      await screen.up(540, 320);
      expect(screen.value('maxDistance'), 25);
      await screen.undo();
      expect(screen.value('maxDistance'), before);
    });

    test('gives the old value back with Escape', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      final Object? before = screen.value('maxDistance');
      await screen.down(480, 320);
      await screen.move(520, 320);
      expect(await screen.hit(BoxKey.escape), isTrue);
      expect(screen.value('maxDistance'), before);
      expect(told.ends, 1);
      await screen.move(560, 320);
      await screen.up(560, 320);
      expect(screen.value('maxDistance'), before);
      expect(told.ends, 1);
      expect(await screen.hit(BoxKey.escape), isFalse);
    });

    test('gives the old value back when the history is full', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      for (int at = 0; at <= UndoStack.defaultCapacity; at++) {
        await screen.write('maxDistance', 30 + at);
      }
      final Object? before = screen.value('maxDistance');
      await screen.down(480, 320);
      await screen.move(520, 320);
      expect(screen.value('maxDistance'), isNot(before));
      expect(await screen.hit(BoxKey.escape), isTrue);
      expect(screen.value('maxDistance'), before);
    });

    test('gives the old value back when a second finger comes', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      final Object? before = screen.value('maxDistance');
      await screen.down(480, 320, touch: true);
      await screen.move(520, 320, touch: true);
      await screen.taken();
      expect(screen.value('maxDistance'), before);
    });

    test('shows itself to the pointer', () async {
      final _Told told = _Told(grips: true);
      final ScreenDriver screen = await told.open();
      await screen.hover(488, 320);
      expect(screen.world.cursor!(), StageCursor.grab);
      await screen.hover(560, 320);
      expect(screen.world.cursor!(), StageCursor.arrow);
      await screen.hover(488, 320);
      await screen.down(488, 320);
      await screen.move(520, 320);
      expect(screen.world.cursor!(), StageCursor.grabbing);
    });
  });

  group('a player who has to stay', () {
    Future<double> walked(_Told told, {required bool byPress}) async {
      final ScreenDriver screen = await told.open();
      final Vector3 before = screen.world.eye.place;
      if (byPress) {
        await screen.pressAt(480, 600);
      } else {
        await screen.held(<String>{'d'});
      }
      await screen.goOn(.5);
      return (screen.world.eye.place - before).length;
    }

    for (final bool byPress in <bool>[true, false]) {
      final String by = byPress ? 'a press on the ground' : 'the keys';
      test('is not moved by $by', () async {
        expect(
          await walked(
            _Told(asPlayer: true, onPressed: false),
            byPress: byPress,
          ),
          greaterThan(.3),
        );
        expect(
          await walked(
            _Told(asPlayer: true, onPressed: false, holds: true),
            byPress: byPress,
          ),
          lessThan(.01),
        );
      });
    }
  });

  group('a player who looked around or walked', () {
    Future<void> edit(_Told told, ScreenDriver screen) async {
      screen.page.run(
        () => told.part.document.write(
          told.part.root.join(_Told.range),
          33,
          step: 'change range',
        ),
      );
      await screen.settle();
      await screen.goOn();
    }

    test('keeps his place after a change of the document', () async {
      final _Told told = _Told(asPlayer: true, onPressed: false);
      final ScreenDriver screen = await told.open();
      final Eye first = screen.world.eye;
      screen.page.run(() {
        screen.world.turnBy(40, 0);
        screen.world.rig.advance(1);
      });
      await edit(told, screen);
      expect(screen.world.eye.yaw, closeTo(first.yaw + 40, .1));
      await screen.pressAt(480, 600);
      await screen.goOn();
      final Vector3 there = screen.world.eye.place;
      expect((there - first.place).length, greaterThan(.3));
      await edit(told, screen);
      expect((screen.world.eye.place - there).length, lessThan(.1));
    });

    test('goes back with Fit', () async {
      final _Told told = _Told(asPlayer: true);
      final ScreenDriver screen = await told.open();
      final Eye first = screen.world.eye;
      screen.page.run(() {
        screen.world.turnBy(40, 0);
        screen.world.rig.advance(1);
        screen.world.resetCamera();
      });
      await screen.see();
      expect(screen.world.eye.yaw, closeTo(first.yaw, .01));
    });
  });

  test('the look is the one of the new view right after the switch', () async {
    final _Told told = _Told(followsAim: true);
    final ScreenDriver screen = await told.open();
    await screen.press('Player');
    expect(told.aims.last!.origin, screen.world.walk.eye.place);
  });

  test('a press that nothing takes sends the player there', () async {
    final _Told told = _Told(asPlayer: true, meets: false);
    final ScreenDriver screen = await told.open();
    await screen.pressAt(480, 600);
    expect(told.presses, isEmpty);
    expect(screen.world.walk.wanted, isNotNull);
  });

  group('the screen of the player', () {
    test('hands over drags and the wheel while a window is open', () async {
      final _Told told = _Told(asPlayer: true, hasScreen: true);
      final ScreenDriver screen = await told.open();
      expect(screen.page.widgets<HudView>().single.onDrag, isNull);
      told.hud = const HudState(window: _Chest());
      await screen.ticks(1);
      final HudView view = screen.page.widgets<HudView>().single;
      expect(view.onDrag, isNotNull);
      expect(view.onScroll, isNotNull);
      view.onRelease!();
      expect(told.ends, 1);
    });

    test('takes presses only while a window is open', () async {
      final _Told told = _Told(asPlayer: true, hasScreen: true);
      final ScreenDriver screen = await told.open();
      expect(screen.page.widgets<HudView>().single.onPress, isNull);
      told.hud = const HudState(window: _Chest());
      await screen.ticks(1);
      final HudView view = screen.page.widgets<HudView>().single;
      expect(view.onPress, isNotNull);
      told.hud = const HudState();
      await screen.ticks(1);
      expect(screen.page.widgets<HudView>().single.onPress, isNull);
    });

    test('shows a window beside the view of the camera as well', () async {
      final _Told told = _Told(hasScreen: true);
      final ScreenDriver screen = await told.open();
      expect(screen.page.widgets<HudView>(), isEmpty);
      told.hud = const HudState(window: _Chest());
      await screen.ticks(1);
      expect(screen.page.widgets<HudView>(), hasLength(1));
    });
  });
}
