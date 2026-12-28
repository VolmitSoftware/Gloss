/// An open menu without a stage around it: what stands in the world at a
/// tick, for a player who looks at something of it.
library;

import 'dart:convert';

import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/kinds/menu/menu_run.dart';
import 'package:gloss_editor/kinds/menu/menu_things.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/preview/menu_place.dart';
import 'package:gloss_editor/session/open_workspace.dart';
import 'package:gloss_editor/stage/hud/stage_event.dart';
import 'package:gloss_editor/stage/stage_situation.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/reading_context.dart';

import '../support/screen_driver.dart';
import 'menus_screen.dart';

final class MenuTable {
  MenuTable._(this.screen, this.menus, this._hangs);

  /// The first one of [menus] is the open one.
  static Future<MenuTable> open(
    Map<String, Map<String, Object?>> menus, {
    MenuPlace Function(HuiMenu menu)? hangs,
  }) async {
    final ScreenDriver screen = await openMenu(json: menus.values.first);
    final MenuTable table = MenuTable._(screen, <String, HuiMenu>{
      for (final MapEntry<String, Map<String, Object?>> menu in menus.entries)
        menu.key: read(menu.value),
    }, hangs);
    table.run.open(menus.keys.first, by: table.stands);
    return table;
  }

  static HuiMenu read(Map<String, Object?> json) =>
      HuiMenu.fromJson(jsonDecode(jsonEncode(json)));

  final MenuPlace Function(HuiMenu menu)? _hangs;
  final ScreenDriver screen;
  final Map<String, HuiMenu> menus;
  final List<MenuPressed> pressed = <MenuPressed>[];
  final List<String> ran = <String>[];
  late final MenuRun run = MenuRun(
    menuOf: (String id) => menus[id],
    hangs: _hangs,
    onPressed: pressed.add,
    ran: (Map<String, Object?> action, double tick) =>
        ran.add('${action['type']} @${tick.round()}'),
  );

  /// He looks north, so what is before him has a smaller z.
  MenuViewer stands = (feet: Vector3.zero, yaw: 180);
  final StageMemory _memory = StageMemory();
  int tick = 0;
  int document = 0;
  late MenuShot shot;

  Vector3 get eyes => stands.feet + const Vector3(0, 1.62, 0);

  StageSituation _now(double at, {required bool plays}) {
    final OpenWorkspace open = screen.session.open!;
    final WorkspaceDoc active = open.store.workspace.docs.first;
    final DocumentReading reading = open.store.readingOf(active);
    return StageSituation(
      ReadingContext(screen.session, open, reading),
      ms: (at * 50).round(),
      tick: at,
      eye: Eye(eyes, yaw: stands.yaw),
      models: WorldModels.none,
      memory: _memory,
      plays: plays,
    );
  }

  /// Draws the present tick for a look at [component], or beside all of them.
  MenuShot draw({String? component, double part = 0, bool plays = true}) =>
      shot = run.draw(
        _now(tick + part, plays: plays),
        by: stands,
        aim: component == null ? _beside : ray(component),
        of: document,
      );

  Ray3 get _beside => Ray3(eyes, const Vector3(0, 0, 1));

  Ray3 ray(String component) =>
      Ray3(eyes, (part(component).plane.center - eyes).normalized);

  /// Lets [count] ticks pass, one picture for each.
  MenuShot pass(int count, {String? component}) {
    for (int i = 0; i < count; i++) {
      tick++;
      draw(component: component);
    }
    return shot;
  }

  MenuPart part(String id) =>
      run.parts.firstWhere((MenuPart part) => part.id == id);
  List<String> get ids => <String>[
    for (final MenuPart part in run.parts) part.id,
  ];

  WorldText? written(String key) {
    for (final StageThing thing in shot.things) {
      if (thing is WorldText && thing.key == 'menu/$key') return thing;
    }
    return null;
  }

  List<String> lines(String key) => <String>[
    for (final StageThing thing in shot.things)
      if (thing is WorldText && _isLine(thing.key, 'menu/$key'))
        for (final List<TextRun> row in thing.rows)
          row.map((TextRun run) => run.text).join(),
  ];

  static bool _isLine(String key, String of) =>
      key == of ||
      key.startsWith('$of/') &&
          int.tryParse(key.substring(of.length + 1)) != null;

  List<StageEvent>? press(
    String component, {
    bool second = false,
    bool shift = false,
  }) => run.press(ray(component), second: second, shift: shift);
}
