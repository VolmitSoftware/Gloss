import 'package:block_stage/block_stage.dart' show Ray3, StageThing, Vector3;

import '../kinds/flow_map/panel_ground.dart'
    show panelMenuPlace, panelTransformFor;
import '../kinds/menu/menu_run.dart';
import '../kinds/menu/menu_things.dart' show partAlong;
import '../logic/behavior_triggers.dart';
import '../logic/world/panel_place.dart';
import '../model/model.dart';
import '../model/runtime_panel_definition.dart';
import '../preview/menu_place.dart';
import '../stage/hud/stage_event.dart';
import '../stage/stage_situation.dart';
import '../state/document_reading.dart';
import '../state/editor_store.dart';
import 'world_documents.dart';

/// The menus that hang in the meadow: the one that the player has open, and
/// those of the panels.
final class WorldMenus {
  WorldMenus({
    required this.documents,
    required this.tell,
    required this.onWorld,
  });

  final WorldDocuments documents;

  /// Hears of what behaviors listen to.
  final void Function(BehaviorEvent event) tell;
  final bool Function(WorldEvent event, double tick) onWorld;

  late final MenuRun own = MenuRun(
    menuOf: _menuOf,
    onWorld: onWorld,
    onPressed: _pressed,
  );
  final Map<String, _Board> _boards = <String, _Board>{};
  String? _told;

  HuiMenu? _menuOf(String id) => documents.of<HuiMenu>()[id];

  void _pressed(MenuPressed press) =>
      tell(BehaviorEvent.menu('menu_click', press.menu, press.id));

  /// The menu that the player has open.
  DocumentReading? get opened => documents.named<HuiMenu>(own.id);

  bool open(String id, MenuViewer by) {
    if (own.isOpen) close();
    final bool opens = own.open(id, by: by);
    _tellOpened();
    return opens;
  }

  void close([MenuEnd end = MenuEnd.action]) {
    own.close(end);
    _tellOpened();
  }

  /// The player was taken to another place. No menu follows him into another
  /// world.
  void teleported({required bool leaves}) {
    leaves ? own.close(MenuEnd.teleport) : own.teleported();
    _tellOpened();
  }

  void clear() {
    own.close();
    _told = null;
    _boards.clear();
  }

  /// `menu_open` and `menu_close`, whichever way it came to that.
  void _tellOpened() {
    final String? now = own.id, before = _told;
    if (now == before) return;
    _told = now;
    if (before != null) tell(BehaviorEvent.menu('menu_close', before));
    if (now != null) tell(BehaviorEvent.menu('menu_open', now));
  }

  bool get moves =>
      own.waits || _boards.values.any((_Board it) => it.run.waits);

  // --- the picture ----------------------------------------------------------------

  /// Everything that hangs there now, by the document that it belongs to.
  /// [places] are the panels that the player sees. One without a place goes
  /// along with him; [pitch] is how far he looks down.
  Map<DocumentReading, List<StageThing>> draw(
    StageSituation Function(DocumentReading reading) nowFor, {
    required Map<DocumentReading, Vector3?> places,
    required MenuViewer by,
    required double pitch,
    required Vector3 eyes,
    required Ray3? aim,
  }) {
    final Map<DocumentReading, List<StageThing>> things =
        <DocumentReading, List<StageThing>>{};
    _boards.removeWhere(
      (String id, _Board _) =>
          !places.keys.any((DocumentReading it) => it.id == id),
    );
    for (final MapEntry<DocumentReading, Vector3?> panel in places.entries) {
      final RuntimePanelDefinition? board = WorldDocuments.boardOf(panel.key);
      if (board == null) continue;
      final _Board shown = _boards[panel.key.id] ??= _Board(this, panel.key.id);
      shown
        ..board = board
        ..at = switch (panel.value) {
          Vector3(:final double x, :final double y, :final double z) =>
            board.transform.copyWith(x: x, y: y, z: z),
          null => panelTransformFor(
            board,
            feet: by.feet,
            yaw: by.yaw,
            pitch: pitch,
          ),
        };
      if (!shown.run.isOpen && !shown.run.open(board.rootMenuId, by: by)) {
        continue;
      }
      final Vector3 way = shown.place - eyes;
      things[panel.key] = shown.run
          .draw(
            nowFor(panel.key),
            by: by,
            aim: panelWithin(way.length, board.visibility.interactionRange)
                ? aim
                : null,
            of: documents.revision,
          )
          .things;
    }
    if (opened case final DocumentReading menu) {
      own.uiScale = documents.store.previewUiScale;
      things[menu] = own
          .draw(nowFor(menu), by: by, aim: aim, of: documents.revision)
          .things;
      _tellOpened();
    }
    return things;
  }

  // --- presses --------------------------------------------------------------------

  /// The run that a press along [ray] goes to: the menu of the player first,
  /// then the panel that the ray meets first.
  MenuRun? along(Ray3 ray, {required Vector3 eyes}) {
    if (own.isOpen && own.meets(ray)) return own;
    MenuRun? nearest;
    double far = double.infinity;
    for (final _Board it in _boards.values) {
      final bool isNear = panelWithin(
        (it.place - eyes).length,
        it.board.visibility.interactionRange,
      );
      if (!isNear || !it.run.isOpen) continue;
      final double? hit = partAlong(ray, it.run.parts)?.hit(ray);
      if (hit == null || hit >= far) continue;
      nearest = it.run;
      far = hit;
    }
    return nearest;
  }

  /// The menu or the panel that [run] shows.
  DocumentReading? readingOf(MenuRun run) {
    if (identical(run, own)) return opened;
    for (final MapEntry<String, _Board> it in _boards.entries) {
      if (identical(it.value.run, run)) return documents.byId(it.key);
    }
    return null;
  }

  /// What waited until [tick], with the run that it comes from. [skips] is the
  /// tick at which the player begins to sneak.
  Iterable<(MenuRun, List<StageEvent>)> reach(
    double tick, {
    bool skips = false,
  }) sync* {
    for (final MenuRun run in <MenuRun>[
      own,
      for (final _Board it in _boards.values) it.run,
    ]) {
      if (!run.waits) continue;
      yield (run, run.reach(tick, skips: skips));
      _tellOpened();
    }
  }

  List<StageEvent> press(
    MenuRun run,
    Ray3 ray, {
    bool second = false,
    bool shift = false,
  }) {
    final List<StageEvent> events =
        run.press(ray, second: second, shift: shift) ?? const <StageEvent>[];
    _tellOpened();
    return events;
  }
}

/// A panel with the menu that it shows.
final class _Board {
  _Board(this._menus, String id) {
    run = MenuRun(
      menuOf: _menus._menuOf,
      key: 'panel-$id',
      hangs: _hangs,
      onWorld: _menus.onWorld,
      onPressed: _menus._pressed,
    );
  }

  final WorldMenus _menus;
  late final MenuRun run;
  late RuntimePanelDefinition board;

  /// In blocks of the meadow.
  late RuntimePanelTransform at;
  Vector3 get place => Vector3(at.x, at.y, at.z);

  MenuPlace _hangs(HuiMenu menu) => panelMenuPlace(
    menu,
    at,
    place: place,
    uiScale: _menus.documents.store.previewUiScale,
  );
}
