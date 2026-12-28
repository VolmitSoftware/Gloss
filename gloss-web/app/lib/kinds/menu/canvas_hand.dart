import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;

import '../../commands/arrange.dart';
import '../../config/editing.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/canvas_scene.dart';
import '../../logic/hui_geometry.dart';
import '../../logic/multi_select.dart';
import '../../logic/viewport_math.dart';
import '../../model/model.dart';
import '../../property/document_editor.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart';
import '../../stage/stage_reading.dart';
import '../../stage/stage_state.dart';
import '../../stage/store_drag.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'canvas_camera.dart';
import 'canvas_painter.dart';
import 'canvas_run.dart';
import 'component_grips.dart';

/// How near an edge or a middle of another component has to be for a drag to
/// take it, and how far a press may slip before it is a drag.
const double _guidePx = 8, _slipPx = 3;

/// How near the edge of a hitbox a press takes it.
const double _edgePx = 7;

/// How near a square of a component a press takes it, with a finger wider.
const double _gripPx = 7, _fingerPx = 14;

enum _Doing {
  nothing,
  looking,
  waiting,
  moving,
  hitbox,
  pulling,
  centre,
  choosing,
}

/// What the pointer and the keys do with the components of a menu: choose,
/// move, copy, look around. One gesture is one step of undo.
final class CanvasHand extends ChangeNotifier {
  CanvasHand({
    required this.run,
    required this.document,
    required this.camera,
    required this.reading,
    required this.arrange,
    required this.onOpen,
  });

  final CanvasRun run;
  final DocumentEditor document;
  final CanvasCamera camera;
  final StageReading reading;
  final Arrange arrange;

  /// Opens the settings of a component.
  final void Function(String id) onOpen;

  /// Whether the document can only be looked at.
  bool locked = false;

  /// The line of the bar while something is dragged.
  final StageNote note = StageNote();

  EditorStore get store => run.store;

  _Doing _doing = _Doing.nothing;
  ({double x, double y}) _last = (x: 0, y: 0);
  ({double x, double y}) _pressed = (x: 0, y: 0);
  bool _slipped = false;
  bool _space = false;
  String? _hovered;

  /// The component that is held, and where in it. Its box moves with the
  /// pointer from there instead of jumping to it.
  String? _held;
  WorldPoint _grab = const WorldPoint(0, 0);
  bool _copies = false;
  StoreDrag? _drag;

  /// A second press opens the component once it is let go, as it can also
  /// begin a drag.
  bool _opens = false;
  Map<String, Vec3> _starts = const <String, Vec3>{};
  WorldBounds? _startBounds;
  Vec3? _hitboxStart;

  /// The square that is held, the one under the pointer, and the menu that is
  /// taken at its middle.
  ComponentGrip? _grip, _overGrip;
  Vec3? _centreStart;
  List<AlignmentGuide> _guides = const <AlignmentGuide>[];

  /// The band, and what was chosen before it.
  WorldPoint _corner = const WorldPoint(0, 0);
  HuiRect? _band;
  Set<String> _before = const <String>{};

  bool get isBusy => _doing != _Doing.nothing;

  CanvasMarks get marks => CanvasMarks(
    grid: store.showGrid,
    hitboxes: store.showHitboxes,
    anchors: store.showAnchors,
    names: store.showNames,
    selected: store.selectionIds,
    primary: store.selectedId,
    hovered: isBusy ? null : _hovered,
    dragged: _doing == _Doing.moving ? _held : null,
    band: _band,
    guides: _guides,
    grips: _doing == _Doing.moving ? const <ComponentGrip>[] : grips,
  );

  StageCursor get cursor => switch (_doing) {
    _Doing.looking => StageCursor.grabbing,
    _Doing.moving || _Doing.hitbox || _Doing.centre => StageCursor.move,
    _Doing.pulling => _grip!.cursor,
    _Doing.choosing => StageCursor.crosshair,
    _Doing.nothing when _space => StageCursor.grab,
    _Doing.nothing || _Doing.waiting =>
      (_grip ?? _overGrip)?.cursor ??
          (_hovered == null ? StageCursor.arrow : StageCursor.pointer),
  };

  late final StageInput input = StageInput(
    onPress: _press,
    onMove: _move,
    onRelease: _release,
    onHover: _hover,
    onLeave: _leave,
    onTravel: _travel,
    onKey: key,
    onDown: (Set<String> down) => _hold(down.contains('space')),
  );

  // --- what is where ------------------------------------------------------------------

  WorldPoint worldAt(StagePoint at) =>
      camera.viewport.screenToWorld(at.x, at.y);

  /// The component under a point, or null.
  CanvasItem? itemAt(StagePoint at) {
    final WorldPoint world = worldAt(at);
    return run.scene.hitTest(world.x, world.y);
  }

  /// The squares of the one component that is chosen.
  List<ComponentGrip> get grips {
    final HuiComponent? chosen = store.selected;
    return locked || chosen == null || store.selectionIds.length != 1
        ? const <ComponentGrip>[]
        : componentGrips(
            run.scene,
            chosen,
            pixels: camera.viewport.pixelsPerBlock,
          );
  }

  ComponentGrip? _gripAt(StagePoint at) {
    ComponentGrip? nearest;
    double best = at.touch ? _fingerPx : _gripPx;
    for (final ComponentGrip grip in grips) {
      final ScreenPoint place = camera.viewport.worldToScreen(
        grip.at.x,
        grip.at.y,
      );
      final double far = math.max(
        (place.x + grip.aside.$1 - at.x).abs(),
        (place.y + grip.aside.$2 - at.y).abs(),
      );
      if (far > best) continue;
      best = far;
      nearest = grip;
    }
    return nearest;
  }

  bool _isCentre(StagePoint at) {
    final Vec3 middle = run.scene.menuOffset;
    final ScreenPoint place = camera.viewport.worldToScreen(middle.x, middle.y);
    final double near = at.touch ? _fingerPx : _gripPx;
    return !locked &&
        (place.x - at.x).abs() <= near &&
        (place.y - at.y).abs() <= near;
  }

  /// The offset that puts a component at a place of the canvas.
  Vec3 offsetAt(WorldPoint world, {double z = 0}) => store.snapVec(
    Vec3(
      _unscaled(world.x, run.scene.menuOffset.x),
      _unscaled(world.y, run.scene.menuOffset.y),
      z,
    ),
  );

  double _unscaled(double world, double origin) {
    final double scale = run.scene.uiScale;
    return (world - origin) / (scale > 0 ? scale : 1);
  }

  static HuiHitbox? _hitboxOf(HuiComponentData? data) => switch (data) {
    HuiButtonData(:final HuiHitbox? hitbox) => hitbox,
    HuiToggleData(:final HuiHitbox? hitbox) => hitbox,
    _ => null,
  };

  /// Whether a press here means the hitbox that stands by itself and not the
  /// icon: at its edge, or where the icon is not.
  bool _meansHitbox(CanvasItem item, WorldPoint at) {
    if (_hitboxOf(item.component.data)?.anchor != HuiHitboxAnchor.menu) {
      return false;
    }
    final HuiRect box = item.hitbox;
    final double near = camera.viewport.pixelsToBlocks(_edgePx);
    if (!box.inflate(near).contains(at.x, at.y)) return false;
    if (box.contains(at.x, at.y) && !item.visual.contains(at.x, at.y)) {
      return true;
    }
    return <double>[
          at.x - box.left,
          at.x - box.right,
          at.y - box.bottom,
          at.y - box.top,
        ].map((double distance) => distance.abs()).reduce(math.min) <=
        near;
  }

  // --- the pointer ----------------------------------------------------------------------

  void _press(StagePoint at) {
    // The menu follows such a press. The menu key sends none before it.
    _menuPress = at.button > 1;
    if (_menuPress) return;
    _last = _pressed = (x: at.x, y: at.y);
    _slipped = false;
    final WorldPoint world = worldAt(at);
    if (at.button == 0 && !_space && _takeGrip(at, world)) return;
    final String? chosen = store.selectedId;
    CanvasItem? item = chosen == null ? null : run.scene.byId(chosen);
    if (item == null || !_meansHitbox(item, world)) {
      item = run.scene.hitTest(world.x, world.y);
    }
    if (shouldPanCanvasGesture(
      pointerType: at.touch ? 'touch' : 'mouse',
      button: at.button,
      spaceHeld: _space,
      hasTarget: item != null,
    )) {
      _doing = _Doing.looking;
      notifyListeners();
      return;
    }
    if (item == null && _isCentre(at)) {
      _centreStart = store.menu.offset.copy();
      _corner = world;
      _doing = _Doing.waiting;
      notifyListeners();
      return;
    }
    if (item == null) {
      _startBand(world, keeps: at.shift);
      return;
    }
    final String id = item.selectionId;
    if (at.shift) {
      store.toggleInSelection(id);
      if (!store.isSelected(id)) return;
    } else {
      choose(id);
    }
    _opens = at.presses == 2;
    _held = id;
    _copies = at.alt;
    _hitboxStart = _meansHitbox(item, world)
        ? _hitboxOf(item.component.data)!.offset.copy()
        : null;
    // From the offset in the file. What is drawn can stand beside it, by the
    // height that the game moves a text or by a motion.
    final WorldPoint start = _placeOf(
      _hitboxStart ?? _componentOf(id)?.offset ?? item.component.offset,
    );
    _grab = WorldPoint(world.x - start.x, world.y - start.y);
    _doing = _Doing.waiting;
    notifyListeners();
  }

  /// Takes the square under a press. With Alt the box that it belongs to moves
  /// instead.
  bool _takeGrip(StagePoint at, WorldPoint world) {
    final ComponentGrip? grip = _gripAt(at);
    final HuiComponent? chosen = store.selected;
    if (grip == null || chosen == null) return false;
    _held = chosen.id;
    _corner = world;
    if (at.alt && grip.ofBox) {
      final Vec3 start = _hitboxOf(chosen.data)?.offset.copy() ?? Vec3.zero();
      final WorldPoint place = _placeOf(start);
      _hitboxStart = start;
      _grab = WorldPoint(world.x - place.x, world.y - place.y);
    } else {
      _grip = grip;
    }
    _doing = _Doing.waiting;
    notifyListeners();
    return true;
  }

  WorldPoint _placeOf(Vec3 offset) {
    final CanvasScene scene = run.scene;
    return WorldPoint(
      scene.menuOffset.x + offset.x * scene.uiScale,
      scene.menuOffset.y + offset.y * scene.uiScale,
    );
  }

  HuiComponent? _componentOf(String id) {
    for (final HuiComponent component in store.lookComponents) {
      if (component.id == id) return component;
    }
    return null;
  }

  /// Where a menu was asked for, and whether at a component, which is chosen
  /// then. The menu key asks at the component that is chosen already.
  ({double x, double y, bool onComponent}) menuAt(StagePoint at) {
    final bool keys = !_menuPress && !isBusy;
    _menuPress = false;
    letGo();
    if (keys) {
      final CanvasItem? chosen = switch (store.selectedId) {
        final String id => run.scene.byId(id),
        null => null,
      };
      if (chosen != null) {
        final ScreenPoint middle = camera.viewport.worldToScreen(
          chosen.visual.x,
          chosen.visual.y,
        );
        return (x: middle.x, y: middle.y, onComponent: true);
      }
    }
    final CanvasItem? item = itemAt(at);
    if (item != null) choose(item.selectionId);
    return (x: at.x, y: at.y, onComponent: item != null);
  }

  bool _menuPress = false;

  /// Makes [id] the one that Properties shows. Inside a group the others stay
  /// chosen.
  void choose(String id) =>
      store.isSelected(id) ? store.addToSelection(id) : store.select(id);

  void _startBand(WorldPoint world, {required bool keeps}) {
    _doing = _Doing.choosing;
    _corner = world;
    _band = marqueeRect(world.x, world.y, world.x, world.y);
    _before = keeps ? Set<String>.of(store.selectionIds) : const <String>{};
    if (!keeps) store.select(null);
    notifyListeners();
  }

  void _move(StagePoint at) {
    final double dx = at.x - _last.x, dy = at.y - _last.y;
    if (!_slipped &&
        (at.x - _pressed.x).abs() < _slipPx &&
        (at.y - _pressed.y).abs() < _slipPx) {
      return;
    }
    _slipped = true;
    _last = (x: at.x, y: at.y);
    final WorldPoint world = worldAt(at);
    switch (_doing) {
      case _Doing.nothing:
        return;
      case _Doing.looking:
        camera.panBy(dx, dy);
      case _Doing.waiting:
        if (_startMoving()) _pull(at, world);
      case _Doing.moving || _Doing.hitbox || _Doing.pulling || _Doing.centre:
        _pull(at, world);
      case _Doing.choosing:
        _band = marqueeRect(_corner.x, _corner.y, world.x, world.y);
        store.selectMany(<String>{
          ..._before,
          ...idsInMarquee(run.scene, _band!),
        });
        notifyListeners();
    }
    reading.setPointer(world.x, world.y);
  }

  bool _startMoving() {
    if (locked) {
      note.say(huiText('Read only'));
      return false;
    }
    _drag = StoreDrag(store);
    final _Doing? one = _hitboxStart != null
        ? _Doing.hitbox
        : _grip != null
        ? _Doing.pulling
        : _centreStart != null
        ? _Doing.centre
        : null;
    if (one != null) {
      _doing = one;
      return true;
    }
    if (_copies) _copy();
    _doing = _Doing.moving;
    _starts = <String, Vec3>{
      for (final HuiComponent component in store.selectedComponents)
        component.id: component.offset.copy(),
    };
    _startBounds = outlineBounds(run.scene, _starts.keys);
    return true;
  }

  /// The copies lie on their originals, and the hand goes on with them.
  void _copy() {
    final List<HuiComponent> originals = store.selectedComponents;
    final int held = originals.indexWhere(
      (HuiComponent component) => component.id == _held,
    );
    final List<String> copies = store.duplicateSelection();
    if (held < 0 || copies.length != originals.length) return;
    _held = copies[held];
  }

  void _pull(StagePoint at, WorldPoint world) {
    double snapped(double value) => at.shift
        ? (value * 10000).roundToDouble() / 10000
        : store.snapValue(value);
    if (_doing == _Doing.pulling) return _pullGrip(at, world, snapped);
    if (_doing == _Doing.centre) return _pullCentre(world, snapped);
    final CanvasScene scene = run.scene;
    final double x = _unscaled(world.x - _grab.x, scene.menuOffset.x);
    final double y = _unscaled(world.y - _grab.y, scene.menuOffset.y);
    if (_doing == _Doing.hitbox) {
      _dragHitbox(Vec3(snapped(x), snapped(y), _hitboxStart!.z));
      return;
    }
    final Vec3? start = _starts[_held];
    final WorldBounds? bounds = _startBounds;
    if (start == null || bounds == null) return;
    // Only the held component meets the grid and the others follow it, so a
    // group keeps its shape.
    final GroupDrag drag = resolveGroupDrag(
      scene: scene,
      startOffsets: _starts,
      startBounds: bounds,
      grabbedId: _held!,
      grabbedTarget: Vec3(snapped(x), snapped(y), start.z),
      guideThresholdBlocks: at.shift
          ? -1
          : camera.viewport.pixelsToBlocks(_guidePx),
    );
    if (drag.offsets.isEmpty) return;
    _guides = drag.guides;
    final bool moves = drag.offsets.entries.any(
      (MapEntry<String, Vec3> entry) =>
          _componentOf(entry.key)?.offset != entry.value,
    );
    if (moves) {
      store.setOffsets(
        drag.offsets.length == 1
            ? 'move $_held'
            : 'move ${drag.offsets.length} components',
        drag.offsets,
      );
    }
    _say(drag.offsets[_held]!, copies: true);
    notifyListeners();
  }

  void _dragHitbox(Vec3 offset) {
    final String id = _held!;
    if (_hitboxOf(_componentOf(id)?.data)?.offset != offset) {
      store.setHitboxOffset(id, offset);
    }
    _say(offset);
    notifyListeners();
  }

  void _pullGrip(
    StagePoint at,
    WorldPoint world,
    double Function(double value) snapped,
  ) {
    final int index = store.lookComponents.indexWhere(
      (HuiComponent component) => component.id == _held,
    );
    if (index < 0) return;
    final Map<JsonPath, Object> values = _grip!.pulled((
      x: _unscaled(world.x - _corner.x, 0),
      y: _unscaled(world.y - _corner.y, 0),
      shift: at.shift,
    ), snapped);
    final JsonPath root = componentsOf(store).at(index);
    String? refused;
    if (values.entries.any(
      (MapEntry<JsonPath, Object> each) =>
          document.read(root.join(each.key)) != each.value,
    )) {
      refused = document.writeAll(<JsonPath, Object?>{
        for (final MapEntry<JsonPath, Object> each in values.entries)
          root.join(each.key): each.value,
      }, step: 'resize $_held');
    }
    note.say(refused ?? gripNote(values));
    notifyListeners();
  }

  /// The menu itself, whose middle is what is held.
  void _pullCentre(WorldPoint world, double Function(double value) snapped) {
    final Vec3 start = _centreStart!;
    final Vec3 next = Vec3(
      snapped(start.x + world.x - _corner.x),
      snapped(start.y + world.y - _corner.y),
      start.z,
    );
    if (store.menu.offset != next) {
      document.write(const JsonPath('offset'), <num>[
        next.x,
        next.y,
        next.z,
      ], step: 'move the menu');
    }
    _say(next);
    notifyListeners();
  }

  void _say(Vec3 offset, {bool copies = false}) => note.say(
    <String>[
      'x ${offset.x.toStringAsFixed(2)}  y ${offset.y.toStringAsFixed(2)}',
      copies
          ? huiText('Alt copies, Shift ignores snap')
          : huiText('Shift ignores snap'),
    ].join('   '),
  );

  /// Null when the browser took the gesture away or a second finger came.
  /// Nothing of it stays then.
  void _release(StagePoint? at) {
    // A finger that only touched the empty canvas wants nothing chosen.
    if (_doing == _Doing.looking &&
        !_slipped &&
        at != null &&
        at.touch &&
        itemAt(at) == null) {
      store.select(null);
    }
    final String? opened = at != null && !_slipped && _opens ? _held : null;
    _end(keeps: at != null);
    if (opened != null) onOpen(opened);
  }

  void _end({required bool keeps}) {
    final _Doing was = _doing;
    _doing = _Doing.nothing;
    _opens = false;
    _held = null;
    _band = null;
    _grip = null;
    _hitboxStart = _centreStart = null;
    _guides = const <AlignmentGuide>[];
    note.say(null);
    final StoreDrag? drag = _drag;
    _drag = null;
    drag?.end(keeps: keeps);
    if (was == _Doing.choosing && !keeps) store.selectMany(_before);
    notifyListeners();
  }

  /// Lets go of what is held, as it was before.
  void letGo() {
    if (isBusy) _end(keeps: false);
  }

  void _hover(StagePoint at) {
    final WorldPoint world = worldAt(at);
    reading.setPointer(world.x, world.y);
    final ComponentGrip? grip = _gripAt(at);
    final bool other = grip?.name != _overGrip?.name;
    _overGrip = grip;
    if (other) notifyListeners();
    _hoverOver(run.scene.hitTest(world.x, world.y)?.selectionId);
  }

  void _leave() {
    reading.clearPointer();
    _overGrip = null;
    _hoverOver(null);
  }

  void _hoverOver(String? id) {
    if (id == _hovered) return;
    _hovered = id;
    notifyListeners();
  }

  void _travel(StagePoint at, double dx, double dy, double zoom) {
    if (dx != 0 || dy != 0) camera.panBy(dx, dy);
    if (zoom != 1) camera.zoomAt(at.x, at.y, zoom);
  }

  void _hold(bool space) {
    if (space == _space) return;
    _space = space;
    notifyListeners();
  }

  // --- keys ---------------------------------------------------------------------------------

  /// The keys of the menu canvas. The ones that every stage has are the
  /// frame's.
  bool key(KeyPress press) {
    if (press.meta || press.control || press.alt) return false;
    // Space only says that a drag looks around.
    if (press.key == BoxKey.space) return true;
    if (press.key == BoxKey.escape && !press.shift) {
      if (isBusy) {
        letGo();
        return true;
      }
      if (store.selectionIds.isEmpty) return false;
      store.select(null);
      return true;
    }
    if (store.selectionIds.isEmpty || locked) return false;
    if (press.key == BoxKey.delete || press.key == BoxKey.backspace) {
      letGo();
      arrange.delete();
      return true;
    }
    final (double, double)? way = switch (press.key) {
      BoxKey.arrowLeft => (-1, 0),
      BoxKey.arrowRight => (1, 0),
      BoxKey.arrowUp => (0, 1),
      BoxKey.arrowDown => (0, -1),
      _ => null,
    };
    if (way == null) return false;
    final double step = press.shift ? huiNudgeStepLarge : huiNudgeStep;
    arrange.nudge(way.$1 * step, way.$2 * step);
    return true;
  }

  @override
  void dispose() {
    letGo();
    note.dispose();
    super.dispose();
  }
}
