import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress, ValueChanged;
import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:block_stage/block_stage.dart' as blocks show StageFrame;

import '../kinds/container_preview/card_run.dart';
import '../kinds/hologram/hologram_boxes.dart';
import '../kinds/hologram/hologram_things.dart';
import '../kinds/menu/menu_run.dart' show MenuRun;
import '../logic/channel_body.dart' show ChatTouch;
import '../model/model.dart';
import '../stage/hud/chat_room.dart';
import '../stage/hud/hud_mark.dart';
import '../stage/hud/hud_view.dart' show HudPress;
import '../stage/hud/parts/chat.dart';
import '../stage/hud/parts/chest.dart';
import '../stage/slots.dart';
import '../stage/world_controller.dart';
import '../stage/world_corners.dart';
import '../stage/world_input.dart';
import '../state/document_reading.dart';
import 'world_containers.dart';
import 'world_hud.dart';
import 'world_run.dart';
import 'world_target.dart';
import 'world_things.dart';
import 'world_wall.dart';

/// What the pointer and the keys do in the meadow. They do what they do in the
/// game, and tell which document they met.
final class WorldHand {
  WorldHand(
    this._run,
    this._world,
    this._things,
    this._hud,
    this._room, {
    required this.onNamed,
    required this.onOpened,
    this._time = _wall,
  });

  final WorldRun _run;
  final WorldController _world;
  final WorldThings _things;
  final WorldHud _hud;
  final ChatRoom<String> _room;

  /// Somebody pressed something of this document, or pressed it twice.
  final void Function(DocumentReading reading) onNamed, onOpened;
  final int Function() _time;

  static int _wall() => DateTime.now().millisecondsSinceEpoch;

  late final WorldInput _camera = WorldInput(_world);

  /// What the camera does with the keys that are not for the player.
  late final StageInput _fly = _camera.input();
  late final StageInput input = _camera.input(
    StageInput(onKey: key, onDown: down, onTravel: _travel),
  );

  void Function() Function(ValueChanged<Duration> onFrame)? _frames;

  /// Gives the frames while a key is down. The page sets it.
  set frames(void Function() Function(ValueChanged<Duration> onFrame) value) {
    _frames = value;
    _camera.frames = value;
  }

  void dispose() {
    _camera.dispose();
    _stopTurning();
  }

  // --- the pointer ----------------------------------------------------------------

  /// The page knows two presses on one place. Two on one thing that has moved
  /// away meanwhile, or on the screen, are known here.
  (String, int)? _last;
  static const int _twice = 350;

  /// Whether this press on the document is the second one.
  bool _isSecond(DocumentReading reading) {
    final int now = _time();
    final (String, int)? last = _last;
    final bool again =
        last != null && last.$1 == reading.id && now - last.$2 <= _twice;
    _last = again ? null : (reading.id, now);
    return again;
  }

  /// Tells of the press on [reading], and answers whether it still is one for
  /// the game.
  bool _names(DocumentReading? reading) {
    if (reading == null) return true;
    if (_isSecond(reading)) {
      onOpened(reading);
      return false;
    }
    onNamed(reading);
    return true;
  }

  Ray3 rayAt(double x, double y) =>
      _world.eye.rayThrough(x, y, _world.widthPx, _world.heightPx);

  /// Where the player points: through the pointer, or through the middle of the
  /// picture while that is elsewhere.
  Ray3? get aim {
    if (_hud.takesPointer) return null;
    if (_world.pointer case final StagePoint at when _world.widthPx > 0) {
      return rayAt(at.x, at.y);
    }
    if (!_world.asPlayer) return null;
    final Eye eye = _world.eye;
    return Ray3(eye.place, eye.forward);
  }

  void pick(StagePoint at) {
    _isIn = true;
    if (at.button == 1) return;
    final bool second = at.button == 2;
    if (_spotAt(at) case final HudSpot spot) {
      return pressSpot(spot.id, second: second);
    }
    final blocks.StageFrame? seen = _world.seen;
    if (seen == null) return;
    _press(
      seen.pick(at.x, at.y),
      rayAt(at.x, at.y),
      second: second,
      shift: at.shift,
      twice: at.presses > 1,
    );
  }

  /// The part of the screen there. A title lies across the middle of the world,
  /// so what stands behind it comes first.
  HudSpot? _spotAt(StagePoint at) {
    final HudSpot? spot = _hud.spotAt(at.x, at.y);
    if (spot?.id case SpotOf(:final String id)
        when _run.documents.byId(id)?.model is GlossSurfaceDoc && _meets(at)) {
      return null;
    }
    return spot;
  }

  /// Whether a press there means something in the world.
  bool _meets(StagePoint at) {
    final Ray3 ray = rayAt(at.x, at.y);
    if (_run.menus.along(ray, eyes: _run.eyes) != null) return true;
    return _things.targets.containsKey(_world.seen?.pick(at.x, at.y)?.key);
  }

  /// A press with the keyboard on the thing [key]: as if the pointer were on
  /// the middle of it.
  void pressKey(String key) {
    final List<ScreenPoint> corners =
        _world.seen?.cornersOf(key) ?? const <ScreenPoint>[];
    if (corners.isEmpty) return;
    double x = 0, y = 0;
    for (final ScreenPoint corner in corners) {
      x += corner.x / corners.length;
      y += corner.y / corners.length;
    }
    _press(_world.seen!.pick(x, y), rayAt(x, y));
  }

  void _press(
    StageHit? hit,
    Ray3 ray, {
    bool second = false,
    bool shift = false,
    bool twice = false,
  }) {
    _run.pressedAt = hit?.point;
    if (_pressMenu(ray, second: second, shift: shift)) return;
    final WorldTarget? target = _things.targets[hit?.key];
    if (_slotAlong(ray)) return _pressCard(ray, second: second);
    final String? creature = switch (target) {
      CreatureTarget(:final String key) => key,
      DocumentTarget(:final DocumentReading reading)
          when reading.model is GlossDamageIndicatorsDoc =>
        _things.creatureAlong(ray),
      _ => null,
    };
    if (creature != null) {
      if (second) return;
      _plays();
      _run.hit(creature);
      return;
    }
    switch (target) {
      case DocumentTarget(:final DocumentReading reading):
        if (reading.model is HuiPreviewDoc) {
          return _pressCard(ray, second: second);
        }
        if (_names(reading) && reading.model is GlossHologramDoc) {
          _pressHologram(reading, second: second, shift: shift);
        }
      case ItemTarget(:final item):
        _goTo(item.placeAt(_run.now));
      case BlockTarget(:final BlockCell cell):
        if (!second) {
          _plays();
          _run.breakBlock(cell);
        } else {
          _place(hit!.point);
        }
      case CreatureTarget():
        return;
      case null:
        if (hit == null || hit.key.isNotEmpty) return;
        if (second) {
          _place(hit.point);
        } else if (twice) {
          _goTo(hit.point);
        }
    }
  }

  /// What a press starts goes on, also in a world that stands.
  void _plays() {
    if (!_run.clock.playing) _run.clock.play();
  }

  bool _pressMenu(Ray3 ray, {required bool second, required bool shift}) {
    final MenuRun? run = _run.menus.along(ray, eyes: _run.eyes);
    if (run == null) return false;
    if (_run.menus.readingOf(run) case final DocumentReading menu) {
      onNamed(menu);
    }
    _plays();
    return _run.pressMenu(
      ray,
      second: second,
      shift: shift || _run.walk.sneaks,
    );
  }

  bool _slotAlong(Ray3 ray) => _run.containers.standing.values.any(
    (WorldContainer it) => it.run.slotAt(ray) != null,
  );

  void _pressCard(Ray3 ray, {required bool second}) {
    for (final WorldContainer it in _run.containers.standing.values) {
      final CardRun card = it.run;
      if (!card.meets(ray)) continue;
      if (_run.documents.byId(it.id) case final DocumentReading reading) {
        onNamed(reading);
      }
      break;
    }
    _plays();
    _run.pressCard(ray, second: second);
  }

  void _pressHologram(
    DocumentReading reading, {
    required bool second,
    required bool shift,
  }) {
    final HologramPicture? picture = _things.holograms[reading.id];
    if (picture == null) return;
    final List<Object?> actions = HologramBoxes(
      reading.model! as GlossHologramDoc,
    ).actions;
    if (actions.isEmpty) return;
    _plays();
    _run.within(
      WorldDeeds.hologramReach,
      () => picture.anchor,
      () => _run.click(
        reading,
        actions,
        trigger:
            '${shift || _run.walk.sneaks ? 'shift_' : ''}'
            '${second ? 'right' : 'left'}_click',
        pages: picture.shown.pages,
        shown: picture.shown.page,
      ),
    );
  }

  void _place(Vector3 point) {
    if (_run.items.held?.block ?? false) _plays();
    _run.placeBlock(WorldWall.cellAt(point, _world.eye.place, before: true));
  }

  void _goTo(Vector3 place) {
    if (_world.asPlayer) {
      _run.walk.walkTo(place, stop: 0);
    } else {
      _run.walk.stand(
        Vector3(place.x, 0, place.z),
        yaw: _run.walk.eye.yaw,
        pitch: _run.walk.eye.pitch,
      );
    }
    _world.notify();
  }

  // --- the screen of the player -----------------------------------------------------

  void pressSpot(Object id, {bool second = false}) {
    switch (id) {
      case SpotOf(:final String id):
        if (_run.documents.byId(id) case final DocumentReading reading) {
          // The list lies over the key that opened it.
          if (_hud.isTouched && reading.model is GlossTablistDoc) {
            _run
              ..showsTab = false
              ..look();
          }
          final bool isPlace =
              reading.model is GlossWaypointDoc ||
              reading.model is GlossMarkerDoc;
          if (_names(reading) && isPlace) {
            if (_run.sight[id]?.place case final Vector3 place) {
              _run.lookAt(place + const Vector3(0, 1, 0));
            }
          }
        }
      case HotbarSlot(:final int at):
        if (second || _run.items.slot == at) {
          _run.items.slot = at;
          throwItem();
        } else {
          choose(at);
        }
      case TouchKey.players:
        _run
          ..showsTab = !_run.showsTab
          ..look();
      case TouchKey.chat:
        _room.show(focuses: true);
      case _ when _run.talk.touches.containsKey(id):
        _names(_run.sight.channel);
      default:
        return;
    }
  }

  void choose(int slot) {
    _run.items.slot = slot;
    _run.look();
  }

  void throwItem() {
    if (_run.items.held == null) return;
    _plays();
    _run.throwItem();
  }

  /// A press while something lies before the world.
  void onScreen(HudPress press) {
    if (_hud.screens.isOpen) return _hud.screens.press(press);
    if (_run.chest?.isOpen ?? false) {
      if (!_isBeside(press)) return _run.pressChest(press);
      _run.closeTop();
      return;
    }
    final Object? id = press.id;
    if (id is HudSuggestion) return _room.suggest('${id.text} ');
    final ChatTouch? touch = _run.talk.touches[id];
    if (touch?.command case final String command) return _room.suggest(command);
    if (touch != null) return;
    if (id is SpotOf) return pressSpot(id);
    _room.press(press);
  }

  /// Whether [press] is on the world beside the chest.
  bool _isBeside(HudPress press) {
    final Object? window = _hud.window;
    if (window is! HudChest) return false;
    final (x: int left, y: int top) = window.originOn(press.sheet);
    return press.x < left ||
        press.x >= left + HudChest.width ||
        press.y < top ||
        press.y >= press.sheet.height - top;
  }

  void onScreenDrag(HudPress press) => _hud.screens.drag(press);
  void onScreenScroll(HudPress press, double way) =>
      _hud.screens.scroll(press, way);

  StageCursor cursor() {
    final StagePoint? at = _world.pointer;
    if (at == null || _world.seen == null) return StageCursor.arrow;
    return _spotAt(at) != null || _meets(at)
        ? StageCursor.pointer
        : StageCursor.arrow;
  }

  // --- the wheel --------------------------------------------------------------------

  double _wheel = 0;
  static const double _notch = 60;

  void _travel(StagePoint at, double dx, double dy, double zoom) {
    if (!_world.asPlayer) return _fly.onTravel!(at, dx, dy, zoom);
    if (at.touch) return;
    _wheel -= math.log(zoom) / .0015;
    if (_wheel.abs() < _notch) return;
    choose(_run.items.slot + _wheel.sign.round());
    _wheel = 0;
  }

  // --- the keys -----------------------------------------------------------------------

  /// Whether somebody plays, so that the Tab key opens the player list and does
  /// not lead out of the picture.
  bool _isIn = false;

  /// Keys that stay with the stage: the clock and the page itself.
  static const Set<String> _ofStage = <String>{'k', 'f'};

  bool key(KeyPress press) {
    if (press.control || press.meta || press.alt) return false;
    if (_hud.screens.key(press)) return true;
    if (press.key == BoxKey.escape) return _escape(press);
    if (_typesAhead(press)) return true;
    if (press.key == BoxKey.tab) return _isIn && !press.shift;
    final String? place = press.place;
    if (press.key == BoxKey.enter || place == 't') {
      _isIn = true;
      _room.show(focuses: true);
      return true;
    }
    if (place == 'slash' || press.character == '/') {
      _isIn = true;
      _room.suggest('/');
      return true;
    }
    if (!_world.asPlayer) {
      return place == 'r' ? _again() : _fly.onKey!(press);
    }
    if (place != null && int.tryParse(place) != null && place != '0') {
      choose(int.parse(place) - 1);
      return true;
    }
    switch (place) {
      case 'q':
        throwItem();
        return true;
      case 'r':
        return _again();
      case _ when _ofStage.contains(place):
        return false;
    }
    if (_fly.onKey!(press)) {
      _isIn = true;
      return true;
    }
    // A letter that does nothing here does not start something elsewhere.
    return place != null && place.length == 1;
  }

  /// Letters that came before the field of the open chat has the keys.
  bool _typesAhead(KeyPress press) {
    final String? letter = press.character;
    if (!_room.open || letter == null) return false;
    _room.insert(letter);
    return true;
  }

  /// A key while the focus is beside the picture: in the field of the chat, or
  /// on what lies before the world.
  bool beside(KeyPress press) {
    if (!_hud.takesPointer) return false;
    if (!press.typing) {
      return _hud.screens.key(press) ||
          press.key == BoxKey.escape && _escape(press);
    }
    if (press.key != BoxKey.tab || press.shift || !_room.open) return false;
    final String? next = _hud.suggestions.firstOrNull;
    if (next == null) return false;
    _room.suggest('$next ');
    return true;
  }

  bool _again() {
    _run.join();
    return true;
  }

  bool _escape(KeyPress press) {
    if (_room.open) {
      _room.hide();
      return true;
    }
    if (_run.closeTop()) return true;
    if (_run.showsTab) {
      _run
        ..showsTab = false
        ..look();
      return true;
    }
    if (_fly.onKey!(press)) return true;
    if (!_isIn) return false;
    _isIn = false;
    return true;
  }

  Set<String> _held = const <String>{};
  bool _runs = false;
  int _stepped = -1000;

  void down(Set<String> down) {
    // Nobody walks on behind a chest.
    final Set<String> keys = _hud.takesPointer ? const <String>{} : down;
    final Set<String> before = _held;
    _held = keys;
    final bool tab = keys.contains('tab') && _isIn;
    if (tab != before.contains('tab') && (tab || _run.showsTab)) {
      _run
        ..showsTab = tab
        ..look();
    }
    if (!_world.asPlayer) return _fly.onDown!(keys);
    _walks(before);
  }

  /// Two quick steps ahead make him run, until he stops.
  void _walks(Set<String> before) {
    bool ahead(Set<String> keys) => keys.contains('w') || keys.contains('up');
    if (!ahead(_held)) {
      _runs = false;
    } else if (!ahead(before)) {
      final int now = _time();
      _runs = now - _stepped <= _twice;
      _stepped = now;
    }
    int on(String key, [String? other]) =>
        _held.contains(key) || _held.contains(other) ? 1 : 0;
    _run.walk.input = WalkInput(
      forward: (on('w', 'up') - on('s', 'down')).toDouble(),
      left: (on('a') - on('d')).toDouble(),
      jump: _held.contains('space'),
      sneak: _held.contains('shift'),
      sprint: _runs,
    );
    _turning = on('right') - on('left');
    _turning == 0 ? _stopTurning() : _turn ??= _frames?.call(_turns);
    _world.notify();
  }

  // --- turning with the arrows ----------------------------------------------------------

  int _turning = 0;
  void Function()? _turn;
  Duration? _turnedAt;

  /// Degrees in a second.
  static const double _speed = 120;

  void _turns(Duration now) {
    final Duration? before = _turnedAt;
    _turnedAt = now;
    if (before == null) return;
    final double seconds = (now - before).inMilliseconds.clamp(0, 100) / 1000;
    _world.turnBy(_turning * _speed * seconds, 0);
  }

  void _stopTurning() {
    _turn?.call();
    _turn = null;
    _turnedAt = null;
  }
}
