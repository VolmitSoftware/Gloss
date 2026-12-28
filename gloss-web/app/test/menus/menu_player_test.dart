/// What the player before a menu does by himself: he looks at the first button
/// once, and walks before a menu that follows him.
library;

import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/kinds/menu/menu_player.dart';
import 'package:gloss_editor/kinds/menu/menu_run.dart' show MenuViewer;
import 'package:gloss_editor/stage/stage_situation.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/world/reading_context.dart';
import 'package:test/test.dart';

import 'menu_table.dart';
import 'menus_screen.dart' show button, menuOf;

final class _Before {
  _Before._(this.table);

  static Future<_Before> open([
    Map<String, Object?> more = const <String, Object?>{},
  ]) async {
    final MenuTable table = await MenuTable.open(<String, Map<String, Object?>>{
      'shop': menuOf(<Object?>[
        button('one', -1, 0),
        button('two', 1, 0),
      ], more),
    });
    table.draw();
    return _Before._(table);
  }

  final MenuTable table;
  final MenuPlayer player = MenuPlayer();
  final StageMemory _memory = StageMemory();
  int tick = 0;

  StageSituation _now({bool plays = true, Eye? asPlayer, Ray3? aim}) {
    final EditorStore store = table.screen.session.open!.store;
    return StageSituation(
      ReadingContext(
        table.screen.session,
        table.screen.session.open!,
        store.readingOf(store.workspace.docs.first),
      ),
      ms: tick * 50,
      tick: tick.toDouble(),
      eye: asPlayer ?? const Eye(Vector3(0, 2, 8), yaw: 180),
      models: WorldModels.none,
      memory: _memory,
      plays: plays,
      asPlayer: asPlayer != null,
      aim: aim,
    );
  }

  void pass(int ticks, {bool follows = false, bool plays = true, Ray3? aim}) {
    for (int i = 0; i < ticks; i++) {
      tick++;
      player.pass(
        _now(plays: plays, aim: aim),
        follows: follows,
      );
    }
  }

  void look(Eye eye) => player.pass(_now(asPlayer: eye), follows: false);

  /// What he looks at by himself, as a point as far away as the menu.
  Vector3? get seen => player
      .glance(table.run.parts, table.run.place!.origin)
      ?.at((table.part('one').plane.center - player.eye).length);
}

void main() {
  test('he looks at the first button once', () async {
    final _Before it = await _Before.open();
    final Vector3 button = it.table.part('one').plane.center;
    it.pass(29);
    expect(it.seen, isNull);
    expect(it.player.glances, isTrue);
    it.pass(8);
    expect(it.seen!.distanceTo(button), lessThan(.01));
    it.pass(30);
    expect(it.seen, isNull);
    expect(it.player.glances, isFalse);
    it.player.begin();
    it.pass(37);
    expect(it.seen!.distanceTo(button), lessThan(.01));
  });

  test('not while the clock stands, nor after somebody pointed', () async {
    final _Before it = await _Before.open();
    it.pass(60, plays: false);
    expect(it.seen, isNull);
    expect(it.player.glances, isTrue);
    it.pass(1, aim: const Ray3(Vector3(0, 2, 8), Vector3(0, 0, -1)));
    it.pass(40);
    expect(it.seen, isNull);
    expect(it.player.glances, isFalse);
  });

  test('before one that follows he walks to and fro', () async {
    final _Before it = await _Before.open();
    it.pass(61, follows: true);
    expect(it.player.stands, MenuPlayer.start);
    double left = 0, right = 0, turned = 0;
    for (int i = 0; i < 160; i++) {
      it.pass(1, follows: true);
      final MenuViewer now = it.player.stands;
      final double aside = now.feet.x - MenuPlayer.start.feet.x;
      left = math.min(left, aside);
      right = math.max(right, aside);
      turned = math.max(turned, (now.yaw - MenuPlayer.start.yaw).abs());
    }
    expect(left, closeTo(-2, .1));
    expect(right, closeTo(2, .1));
    expect(turned, greaterThan(10));
    final MenuViewer there = it.player.stands;
    it.pass(20);
    expect(it.player.stands, there, reason: 'nothing follows him');
  });

  test('from his own eyes he goes where somebody steers him', () async {
    final _Before it = await _Before.open();
    it.look(const Eye(Vector3(2, 1.62, 5), yaw: 90));
    expect(it.player.stands.feet.distanceTo(const Vector3(2, 0, 5)), 0);
    expect(it.player.stands.yaw, 90);
    expect(it.player.stepsAt(it.tick * 50), isTrue);
    expect(it.player.glances, isFalse);
    it.pass(12);
    it.look(const Eye(Vector3(2, 1.62, 5), yaw: 100));
    expect(it.player.stepsAt(it.tick * 50), isFalse);
  });
}
