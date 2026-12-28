import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress, Widget;

import '../../logic/mc_text.dart' show mcDefaultTextColor;
import '../../property/property_context.dart';
import '../../stage/hud/action_run.dart';
import '../../stage/hud/hud_mark.dart' show HudSheet;
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_view.dart' show HudPress;
import '../../stage/hud/live_hud.dart';
import '../../stage/hud/screens/screen_run.dart';
import '../../stage/hud/stage_event.dart';
import '../../stage/playback.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart' show WorkspaceDoc, WorkspaceDocKind;
import '../inventory/chest_run.dart';
import '../scoreboard/game_text.dart';
import '../surface/surface_event.dart';

/// What somebody did with a hologram: the page he turned to, and what its
/// actions put on his screen.
final class HologramRun extends ChangeNotifier {
  HologramRun(this._part) {
    live.addListener(notifyListeners);
    screens.addListener(notifyListeners);
    _clock.addListener(_moved);
  }

  final PropertyContext _part;
  late final LiveHud live = LiveHud(
    (String text, {int color = mcDefaultTextColor}) =>
        GameText(_part, _clock.ms).read(text, color: color),
  );
  late final ActionRun _actions = ActionRun(
    scope: (Map<String, Object> more) => _part.session.sample.condition(
      more: <String, Object>{
        ...GameText.knownOf(_part.session, _store),
        ...more,
      },
    ),
    texts: (Map<String, Object> more) =>
        GameText.samplesOf(_part.session, _store, more: more),
    name: _part.session.sample.name,
    answer: _answer,
  );

  /// A book, a prompt or a dialog that an action opened.
  late final ScreenRun screens = ScreenRun(
    _part.session,
    read: live.read,
    say: live.say,
    onAnswer: _actions.follow,
  );

  /// The chest that an action opened.
  ChestRun? _chest;

  void _open(InventoryEvent chest) {
    final bool isThere = _store.workspace.docs.any(
      (WorkspaceDoc doc) =>
          doc.kind == WorkspaceDocKind.inventory && doc.runtimeId == chest.id,
    );
    if (!isThere) return;
    _shut();
    _chest = ChestRun(
      _part.session,
      _store,
      live.read,
      opens: chest.id,
      args: chest.args,
    )..addListener(notifyListeners);
  }

  void _shut() {
    _chest
      ?..removeListener(notifyListeners)
      ..dispose();
    _chest = null;
  }

  ScreenRun get _front => _chest?.screens ?? screens;

  /// What of the page lies over the screen.
  List<Widget> Function(HudSheet sheet, double gui)? get over =>
      _front.isOpen ? _front.over : null;

  /// [standing] with everything that the actions brought before the player.
  HudState on(HudState standing, GameText text) {
    final double now = _clock.ticks;
    final HudState shown = live.over(standing, now);
    final ChestRun? chest = _chest;
    return chest == null
        ? screens.on(shown)
        : chest.screens.on(
            chest.live.over(shown, now).copyWith(window: chest.windowFor(text)),
          );
  }

  void onScreen(HudPress press) =>
      _chest == null ? screens.press(press) : _chest!.press(press);

  bool key(KeyPress press) {
    if (_front.key(press)) return true;
    if (press.key != BoxKey.escape || _chest == null) return false;
    _shut();
    notifyListeners();
    return true;
  }

  Playback get _clock => _part.session.playback;
  EditorStore get _store => _part.workspace.store;

  /// Null until he turned it.
  String? get page => _page;
  String? _page;
  List<String> _pages = const <String>[];
  String? _shown;

  /// A click with [trigger], such as `left_click`, while [shown] of [pages]
  /// is there.
  void press(
    List<Object?> actions, {
    required String trigger,
    required List<String> pages,
    required String? shown,
  }) {
    _pages = pages;
    _shown = shown;
    _actions
      ..name = _part.session.sample.name
      ..start(actions, owner: 'hologram', trigger: trigger, tick: _clock.ticks);
    notifyListeners();
  }

  void _moved() {
    if (_actions.waits) _actions.reach(_clock.ticks);
  }

  void _answer(StageEvent event, double tick) {
    switch (event) {
      // Nothing else can be opened from here
      // (`HologramActionContext.navigate`).
      case NavigateEvent(:final String mode, :final String? target):
        if (mode != 'page') return;
        if (turned(_pages, _shown, target) case final String next) {
          _page = _shown = next;
          notifyListeners();
        }
      case SurfaceEvent(:final String id):
        if (surfaceEvent(id, _store, _part.session)
            case final StageEvent sent) {
          live.answer(sent, tick);
        }
      case InventoryEvent():
        _open(event);
      case BookEvent() || PromptEvent() || DialogEvent():
        screens.open(event);
      default:
        live.answer(event, tick);
    }
  }

  /// `HologramPage.resolve`.
  static String? turned(List<String> pages, String? now, String? target) {
    if (pages.isEmpty || target == null || target.trim().isEmpty) return null;
    final String wanted = target.trim();
    final int at = now == null || !pages.contains(now) ? 0 : pages.indexOf(now);
    return switch (wanted.toLowerCase()) {
      'next' => pages[(at + 1) % pages.length],
      'prev' => pages[(at + pages.length - 1) % pages.length],
      _ => pages.contains(wanted) ? wanted : null,
    };
  }

  /// Whether something goes on by itself.
  bool get moves =>
      live.movesAt(_clock.ticks) ||
      _actions.waits ||
      screens.moves ||
      (_chest?.moves ?? false);

  @override
  void dispose() {
    _clock.removeListener(_moved);
    screens.dispose();
    _shut();
    live
      ..removeListener(notifyListeners)
      ..dispose();
    super.dispose();
  }
}
