import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;

import '../../model/gloss_inventory.dart';
import '../../model/json_codec.dart' show HuiFormatException;
import '../../session/editor_session.dart';
import '../../stage/hud/action_run.dart';
import '../../stage/hud/hud_view.dart' show HudPress;
import '../../stage/hud/live_hud.dart';
import '../../stage/hud/parts/window.dart';
import '../../stage/hud/screens/screen_run.dart';
import '../../stage/hud/stage_event.dart';
import '../../stage/playback.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace.dart' show WorkspaceDoc, WorkspaceDocKind;
import '../scoreboard/game_text.dart';
import '../surface/surface_event.dart';
import 'chest_pages.dart';
import 'chest_toggles.dart';
import 'chest_view.dart';
import 'chest_window.dart';

/// A chest that somebody plays with: its page, its toggles, which chest it is
/// after `navigate`, and what its actions did on the screen.
final class ChestRun extends ChangeNotifier {
  /// With [live] the actions write on a screen that somebody else shows.
  ChestRun(
    this.session,
    this.store,
    HudReader read, {
    this.opens,
    this.args = const <String, Object?>{},
    this.onWorld,
    this.onPressed,
    this.onTeleport,
    LiveHud? live,
  }) : live = live ?? LiveHud(read),
       _ownsLive = live == null,
       _other = opens {
    this.live.addListener(notifyListeners);
    screens.addListener(notifyListeners);
    _clock.addListener(_moved);
    actions.values.addAll(_args);
  }

  final EditorSession session;
  final EditorStore store;
  final LiveHud live;
  final bool _ownsLive;

  /// The id of the chest it begins with, or null for the open document.
  final String? opens;

  /// What it was opened with, `args.page` in its texts and conditions. Another
  /// chest that navigation opens keeps it.
  final Map<String, Object?> args;
  late Map<String, Object> _args = _variablesOf(args);

  /// Is told of a press before its actions run: the id of the chest and the
  /// number of the slot.
  final void Function(String chest, int slot)? onPressed;

  /// See [ActionRun.onWorld].
  final bool Function(WorldEvent event, double tick)? onWorld;

  /// Takes the player to another place. Without it the screen only names it.
  final void Function(TeleportEvent to)? onTeleport;
  final ChestToggles toggles = ChestToggles();
  late final ActionRun actions = ActionRun(
    scope: (Map<String, Object> more) => session.sample.condition(
      more: <String, Object>{...GameText.knownOf(session, store), ...more},
    ),
    texts: (Map<String, Object> more) =>
        GameText.samplesOf(session, store, more: more),
    name: session.sample.name,
    answer: _answer,
    onWorld: onWorld,
  );

  /// What an action opened in front of the chest.
  late final ScreenRun screens = ScreenRun(
    session,
    read: live.read,
    say: live.say,
    onAnswer: actions.follow,
  );

  Playback get _clock => session.playback;

  bool get isOpen => _open;
  bool _open = true;

  /// The id of the chest that is open, null for the open document.
  String? get other => _other;
  String? _other;

  int get page => _page;
  int _page = 0;

  /// `InventoryNavigationHistory`, where null is the open document.
  final List<String?> _before = <String?>[];

  /// The look and the window that were drawn last, for a press.
  int? _look;
  ChestWindow? _window;

  GlossInventoryDoc? get document => switch (_other) {
    null => store.inventoryDoc,
    final String id => _named(id),
  };

  GlossInventoryDoc? _named(String id) {
    for (final WorkspaceDoc each in store.workspace.docs) {
      if (each.kind != WorkspaceDocKind.inventory || each.runtimeId != id) {
        continue;
      }
      if (_read case (final String json, final GlossInventoryDoc? document)
          when json == each.json) {
        return document;
      }
      GlossInventoryDoc? document;
      try {
        document = decodeGlossInventoryDoc(each.json);
      } on HuiFormatException {
        document = null;
      }
      _read = (each.json, document);
      return document;
    }
    return null;
  }

  /// The other chest that was read last.
  (String, GlossInventoryDoc?)? _read;

  /// The chest as [seen] has it, or null while none is open.
  HudWindow? windowFor(GameText seen) {
    final GameText text = seen.knowing(_args);
    final GlossInventoryDoc? document = this.document;
    if (!_open || document == null || !text.shows(document.extras['show'])) {
      return null;
    }
    final int look = ChestView.lookFor(document, text);
    // Another look starts with other toggles.
    if (_look != null && _look != look) toggles.clear();
    _look = look;
    final ChestView view = ChestView(
      document,
      text,
      catalogs: session.catalogs,
      look: look,
      page: _page,
      toggles: toggles,
      values: actions.values,
    );
    _window = view.window;
    return view.hud(
      id: (ChestSlot slot) =>
          const <String>{'button', 'toggle'}.contains(slot.body['type'])
          ? slot.index
          : null,
      items: sampleItems(session.catalogs),
    );
  }

  // --- presses -------------------------------------------------------------------

  /// A press on what [windowFor] or an action opened.
  void press(HudPress press) {
    if (screens.isOpen) return screens.press(press);
    if (press.id case final int index) {
      _press(
        index,
        '${press.shift ? 'shift_' : ''}${press.second ? 'right' : 'left'}_click',
      );
    }
  }

  bool key(KeyPress press) {
    if (screens.key(press)) return true;
    if (!_open || screens.isOpen || press.key != BoxKey.escape) return false;
    _close();
    return true;
  }

  void _press(int index, String trigger) {
    final ChestWindow? window = _window;
    if (!_open || window == null || index >= window.slots.length) return;
    final ChestSlot slot = window.slots[index];
    onPressed?.call(_other ?? store.menuId, index);
    final bool toggle = slot.body['type'] == 'toggle';
    final bool on = toggles.isOn(index, listed: slot.listed);
    actions
      ..name = session.sample.name
      ..named = switch (document?.extras['actions']) {
        final Map<String, Object?> named => named,
        _ => const <String, Object?>{},
      };
    final (bool, String?) before = (_open, _other);
    final bool ended = actions.start(
      slot.body[!toggle
          ? 'actions'
          : on
          ? 'falseActions'
          : 'trueActions'],
      owner: '${slot.listed ? 'list' : 'slot'}-$index',
      trigger: trigger,
      tick: _clock.ticks,
      own: slot.variables,
    );
    if (toggle && ended && before == (_open, _other)) {
      toggles.flip(index, listed: slot.listed);
    }
    notifyListeners();
  }

  /// Opens the chest it began with again.
  void reopen() {
    _before.clear();
    _args = _variablesOf(args);
    _show(opens);
  }

  void _show(String? id) {
    _open = true;
    _other = id;
    _page = 0;
    _look = null;
    toggles.clear();
    actions.values.clear();
    actions.values.addAll(_args);
    notifyListeners();
  }

  static Map<String, Object> _variablesOf(Map<String, Object?> args) =>
      <String, Object>{
        for (final MapEntry<String, Object?> each in args.entries)
          'args.${each.key}': ?switch (each.value) {
            final num number => number.toDouble(),
            final Object? other => other,
          },
      };

  void _close() {
    _open = false;
    _before.clear();
    notifyListeners();
  }

  // --- what actions do --------------------------------------------------------------

  void _moved() {
    if (actions.waits) actions.reach(_clock.ticks);
  }

  void _answer(StageEvent event, double tick) {
    switch (event) {
      case CloseEvent() || NavigateEvent(mode: 'close'):
        _close();
      case InventoryEvent(:final String id, :final Map<String, Object?> args):
        if (!_has(id)) return;
        _args = _variablesOf(args);
        _show(_ownId(id));
      case NavigateEvent(mode: 'page', :final String? target):
        final ChestWindow? window = _window;
        if (window == null || window.cells.isEmpty) return;
        _page = ChestPages.target(
          target,
          _page,
          window.entries,
          window.pageSize,
        );
        notifyListeners();
      case NavigateEvent(:final String mode, :final String? target):
        _go(mode, target);
      case DialogEvent():
        // The client goes back to the chest behind it.
        screens.open(event);
      case SurfaceEvent(:final String id):
        if (surfaceEvent(id, store, session) case final StageEvent sent) {
          live.answer(sent, tick);
        }
      case BookEvent() || PromptEvent():
        _close();
        screens.open(event);
      case TeleportEvent() when onTeleport != null:
        onTeleport!(event);
      default:
        live.answer(event, tick);
    }
  }

  void _go(String mode, String? target) {
    switch (mode) {
      case 'back':
        if (_before.isNotEmpty) _show(_before.removeLast());
      case 'home':
        _before.clear();
        _show(opens);
      default:
        if (target == null || !_has(target)) return;
        if (mode == 'push') _before.add(_other);
        _show(_ownId(target));
    }
  }

  bool _has(String id) => _ownId(id) == null || _named(id) != null;

  String? _ownId(String id) {
    final String? active = store.workspace.activeId;
    return store.workspace.docs.any(
          (WorkspaceDoc doc) =>
              doc.id == active &&
              doc.kind == WorkspaceDocKind.inventory &&
              doc.runtimeId == id,
        )
        ? null
        : id;
  }

  /// Whether something goes on by itself.
  bool get moves =>
      live.movesAt(_clock.ticks) || actions.waits || screens.moves;

  @override
  void dispose() {
    _clock.removeListener(_moved);
    screens.dispose();
    live.removeListener(notifyListeners);
    if (_ownsLive) live.dispose();
    super.dispose();
  }
}
