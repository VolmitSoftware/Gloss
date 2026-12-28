import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress, Widget;
import 'package:block_stage/block_stage.dart' show Ray3, StageThing, Vector3;

import '../../config/showcase_flavor.dart' show ShowcaseDrop;
import '../../logic/mc_text.dart' show mcDefaultTextColor;
import '../../model/model.dart';
import '../../preview/action_log.dart';
import '../../preview/menu_place.dart';
import '../../preview/sound_mark.dart';
import '../../property/property_context.dart';
import '../../session/editor_session.dart';
import '../../stage/hud/hud_mark.dart' show HudSheet;
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_view.dart' show HudPress;
import '../../stage/hud/live_hud.dart';
import '../../stage/hud/parts/chest.dart';
import '../../stage/hud/parts/hotbar.dart';
import '../../stage/hud/parts/item.dart';
import '../../stage/hud/parts/window.dart';
import '../../stage/hud/screens/screen_run.dart';
import '../../stage/hud/stage_event.dart';
import '../../stage/playback.dart';
import '../../stage/stage_situation.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart' show WorkspaceDoc, WorkspaceDocKind;
import '../../world/world_documents.dart';
import '../../world/world_effects.dart';
import '../../world/world_items.dart';
import '../inventory/chest_run.dart';
import '../scoreboard/game_text.dart';
import '../surface/surface_event.dart';
import 'menu_log.dart';
import 'menu_run.dart';

/// A menu that somebody plays with, and what its actions bring before him:
/// chat, titles, windows, the next menu, the things he gets.
///
/// ```dart
/// final MenuGame game = MenuGame(part, first: () => store.menuId);
/// final MenuShot shot = game.draw(now, by: by, aim: now.aim);
/// game.press(ray);
/// final HudState screen = game.screenAt(now);
/// ```
final class MenuGame extends ChangeNotifier {
  MenuGame(this._part, {required this.first, this.hangs}) {
    live.addListener(notifyListeners);
    screens.addListener(notifyListeners);
    _clock.addListener(_reach);
    _session.sample.addListener(_edited);
    _store.addListener(_edited);
    _store.workspace.addListener(_edited);
  }

  final PropertyContext _part;

  /// The id of the menu that it begins with.
  final String Function() first;

  /// See [MenuRun.hangs].
  final MenuPlace Function(HuiMenu menu)? hangs;

  /// Whether a `take` finds too little.
  bool isPoor = false;

  EditorSession get _session => _part.session;
  EditorStore get _store => _part.workspace.store;
  Playback get _clock => _session.playback;
  late final PlayLog _log = PlayLog.of(_part.workspace);
  late final WorldDocuments _documents = WorldDocuments(_store);
  final WorldItems _items = WorldItems();
  final WorldEffects effects = WorldEffects();

  late final MenuRun run = MenuRun(
    menuOf: (String id) => _documents.of<HuiMenu>()[id],
    hangs: hangs,
    onPressed: _pressed,
    onOpenedAgain: _log.openedAgain,
    ran: _ran,
    onWorld: _inWorld,
  );

  late final LiveHud live = LiveHud(_read);
  late final ScreenRun screens = ScreenRun(
    _session,
    read: _read,
    say: live.say,
    onAnswer: (ScreenAnswer answer, double tick) =>
        _bring(run.follow(answer, tick)),
  );

  HudReader get _read =>
      (String text, {int color = mcDefaultTextColor}) => GameText(
        _part,
        _clock.ms,
        values: run.values,
      ).read(text, color: color);

  // --- the menu -----------------------------------------------------------------

  String? _first;
  bool _isStale = false;
  int _changes = 0;

  void _edited() {
    _isStale = true;
    _changes++;
  }

  /// The menu for a player who stands at [by] and looks along [aim].
  MenuShot draw(StageSituation now, {required MenuViewer by, Ray3? aim}) {
    if (_isStale) {
      _isStale = false;
      _documents.refresh();
    }
    _by = by;
    run.uiScale = _store.previewUiScale;
    if (_first != first() || !run.isOpen && run.end == null) {
      _first = first();
      run.open(_first!, by: by);
    }
    final MenuShot shot = run.draw(
      now,
      by: by,
      aim: aim,
      of: (_documents.revision, _changes),
    );
    _log.follow(run.values);
    return shot;
  }

  late MenuViewer _by;

  /// Opens the first menu anew where the player stands.
  void reopen() {
    if (_first case final String id) run.open(id, by: _by);
    _shut();
    screens.close();
    notifyListeners();
  }

  void died() => _ends(run.died);
  void teleported() => _ends(run.teleported);

  void _ends(void Function() end) {
    end();
    notifyListeners();
  }

  // --- presses --------------------------------------------------------------------

  /// Answers whether the press met something.
  bool press(Ray3 ray, {bool second = false, bool shift = false}) {
    final List<StageEvent>? events = run.press(
      ray,
      second: second,
      shift: shift,
    );
    if (events == null) return false;
    _bring(events);
    return true;
  }

  void pressPart(String id, {bool second = false, bool shift = false}) =>
      _bring(run.pressPart(id, second: second, shift: shift));

  void _pressed(MenuPressed press) {
    _from = run.shownAt(press.id) ?? press.part.at;
    _log.pressed(press);
  }

  /// The place of what was pressed last.
  Vector3 _from = Vector3.zero;

  void _ran(Map<String, Object?> action, double tick) {
    LoggedAction logged;
    try {
      logged = loggedActionFrom(HuiAction.fromJson(action), values: run.values);
    } on HuiFormatException {
      logged = LoggedNothing('${action['type']}');
    }
    _log.ran(logged, tick);
  }

  void _reach() {
    if (run.waits) _bring(run.reach(_clock.ticks));
  }

  // --- what comes of them -----------------------------------------------------------

  void _bring(List<StageEvent> events) {
    final double tick = _clock.ticks;
    for (final StageEvent event in events) {
      switch (event) {
        case SurfaceEvent(:final String id):
          if (surfaceEvent(id, _store, _session) case final StageEvent sent) {
            live.answer(sent, tick);
          }
        case InventoryEvent():
          _open(event);
        case BookEvent() || PromptEvent() || DialogEvent():
          screens.open(event);
        case SoundEvent(:final String sound):
          _heard = (sound: sound, tick: tick, at: _from);
        default:
          live.answer(event, tick);
      }
    }
    notifyListeners();
  }

  /// Answers whether the list of actions goes on.
  bool _inWorld(WorldEvent event, double tick) {
    if (event.type == 'take' && !isPoor) {
      // He has what the menu asks for.
      _answer(WorldEvent(<String, Object?>{...event.action, 'type': 'give'}));
    }
    return _answer(event, tick);
  }

  bool _answer(WorldEvent event, [double? tick]) => effects.answer(
    event,
    tick ?? _clock.ticks,
    scope: GameText(_part, _clock.ms, values: run.values).person,
    items: _items,
    at: _by.feet,
    time: _session.sample.time,
    tell: (String message) =>
        live.answer(MessageEvent(message), tick ?? _clock.ticks),
  );

  ({String sound, double tick, Vector3 at})? _heard;

  /// The sound that was played last, where it comes from.
  List<StageThing> soundAt(StageSituation now) => switch (_heard) {
    null => const <StageThing>[],
    (:final String sound, :final double tick, :final Vector3 at) => soundMark(
      'sound',
      sound,
      at,
      age: _clock.ticks - tick,
      eye: now.eye,
    ),
  };

  bool get _sounds => switch (_heard) {
    null => false,
    (sound: _, :final double tick, at: _) =>
      _clock.ticks < tick + soundMarkTicks,
  };

  // --- his screen ---------------------------------------------------------------------

  /// The chest that an action opened last. What it brought to the screen stays
  /// there after it was closed.
  ChestRun? _chest;
  bool _chestIsOpen = false;

  void _open(InventoryEvent chest) {
    final bool isThere = _store.workspace.docs.any(
      (WorkspaceDoc doc) =>
          doc.kind == WorkspaceDocKind.inventory && doc.runtimeId == chest.id,
    );
    if (!isThere) return;
    _drop();
    _chest = ChestRun(
      _session,
      _store,
      _read,
      opens: chest.id,
      args: chest.args,
      onWorld: _inWorld,
    )..addListener(notifyListeners);
    _chestIsOpen = true;
  }

  void _shut() => _chestIsOpen = false;

  void _drop() {
    _chest
      ?..removeListener(notifyListeners)
      ..dispose();
    _chest = null;
    _chestIsOpen = false;
  }

  ChestRun? get _front => _chestIsOpen && _chest!.isOpen ? _chest : null;
  ScreenRun get _screens =>
      _chest != null && _chest!.screens.isOpen ? _chest!.screens : screens;

  /// Boxes over the screen, such as the field of a chat.
  List<Widget> over(HudSheet sheet, double gui) =>
      _screens.isOpen ? _screens.over(sheet, gui) : const <Widget>[];

  /// What the player has before him. His hotbar shows in his own view only.
  HudState screenAt(StageSituation now) {
    final double tick = _clock.ticks;
    HudState shown = live.over(
      HudState(hotbar: now.asPlayer ? _hotbar(now) : null),
      tick,
    );
    if (_chest case final ChestRun chest) shown = chest.live.over(shown, tick);
    if (_front case final ChestRun chest) {
      _window = chest.windowFor(GameText(_part, now.ms, values: run.values));
      shown = shown.copyWith(window: _window);
    }
    return _screens.on(shown);
  }

  HudWindow? _window;

  HudHotbar? _hotbar(StageSituation now) => HudHotbar.of(
    _session.sample,
    items: <HudItem?>[
      for (final ShowcaseDrop? stack in _items.hotbar)
        stack == null
            ? null
            : HudItem(
                stack.material,
                picture: now.catalogs.textureFor(stack.material),
                count: stack.amount,
              ),
    ],
  );

  void onScreen(HudPress press) {
    if (_screens.isOpen) return _screens.press(press);
    if (!_isBeside(press)) return _front?.press(press);
    _shut();
    notifyListeners();
  }

  /// Whether [press] is on the world beside the chest.
  bool _isBeside(HudPress press) {
    final Object? window = _window;
    if (window is! HudChest) return false;
    final (x: int left, y: int top) = window.originOn(press.sheet);
    return press.x < left ||
        press.x >= left + HudChest.width ||
        press.y < top ||
        press.y >= press.sheet.height - top;
  }

  void onScreenDrag(HudPress press) => _screens.drag(press);
  void onScreenScroll(HudPress press, double way) =>
      _screens.scroll(press, way);

  bool key(KeyPress press) {
    if (_screens.key(press)) return true;
    if (press.key != BoxKey.escape || _front == null) return false;
    _shut();
    notifyListeners();
    return true;
  }

  /// Whether something goes on by itself beside the menu.
  bool get moves {
    final double tick = _clock.ticks;
    return live.movesAt(tick) ||
        run.waits ||
        screens.moves ||
        effects.movesAt(tick) ||
        _sounds ||
        (_chest?.moves ?? false);
  }

  @override
  void dispose() {
    _clock.removeListener(_reach);
    _session.sample.removeListener(_edited);
    _store.removeListener(_edited);
    _store.workspace.removeListener(_edited);
    _drop();
    screens.dispose();
    live
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
