import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;

import '../../stage/slots.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import '../../state/workspace_panel.dart';
import 'flow_board.dart';
import 'flow_camera.dart';
import 'flow_lines.dart';

/// How far Shift and an arrow key move a menu.
const double flowNudge = 16;

enum _Doing { nothing, panning, moving }

/// What the pointer and the keys do with the board: choose a menu, move it,
/// open it, look around. One gesture is one step of undo.
final class FlowHand extends ChangeNotifier {
  FlowHand({
    required this.store,
    required this.camera,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onPlay,
  });

  final EditorStore store;
  final FlowCamera camera;
  final String? Function() selected;
  final void Function(String? id) onSelect;

  /// Opens the menu itself.
  final void Function(String id) onOpen;

  /// Plays the way along a line.
  final void Function(FlowLine line) onPlay;
  bool locked = false;

  String? get hovered => _doing == _Doing.nothing ? _hovered : null;
  String? _hovered;

  /// The line under the pointer where no menu lies over it.
  FlowLine? get pointed => _doing == _Doing.nothing ? _pointed : null;
  FlowLine? _pointed;

  /// The one that was pressed, until the hand moves.
  FlowLine? _pressed;

  _Doing _doing = _Doing.nothing;
  bool _space = false, _wrote = false;
  FlowNode? _node;

  /// The menu that a second press opens once it is let go, as it can also
  /// begin a drag.
  String? _opens;
  ({double x, double y}) _from = (x: 0, y: 0);
  ({double x, double y}) _last = (x: 0, y: 0);

  /// Where the menus stood when the gesture began.
  Map<String, WorkspacePanelPoint> _places =
      const <String, WorkspacePanelPoint>{};

  FlowBoard get _board => FlowMap.of(store);

  FlowNode? nodeAt(StagePoint at) =>
      _board.at(camera.toBoardX(at.x), camera.toBoardY(at.y));

  /// How far beside a line it is still meant, in pixels of the screen.
  static const double _reach = 7, _touchReach = 16;

  FlowLine? _lineAt(StagePoint at) => _board.lineAt(
    camera.toBoardX(at.x),
    camera.toBoardY(at.y),
    within: (at.touch ? _touchReach : _reach) / camera.zoom,
  );

  StageCursor get cursor => switch (_doing) {
    _Doing.panning => StageCursor.grabbing,
    _Doing.moving when _wrote => StageCursor.move,
    _ when _space => StageCursor.grab,
    _ =>
      _hovered == null && _pointed == null
          ? StageCursor.arrow
          : StageCursor.pointer,
  };

  StageInput input(void Function(StagePoint at) onMenu) => StageInput(
    onPress: _press,
    onMove: _move,
    onHover: (StagePoint at) {
      final String? id = nodeAt(at)?.id;
      _hoverOver(id, id == null ? _lineAt(at) : null);
    },
    onRelease: _release,
    onLeave: () => _hoverOver(null, null),
    onTravel: _travel,
    onKey: key,
    onDown: (Set<String> down) => _hold(down.contains('space')),
    onMenu: onMenu,
  );

  void _press(StagePoint at) {
    if (at.button > 1) return;
    _last = (x: at.x, y: at.y);
    _wrote = false;
    final FlowNode? node = nodeAt(at);
    if (node == null || at.button == 1 || _space) {
      if (at.button == 0 && !_space) {
        onSelect(null);
        _pressed = _lineAt(at);
        _from = _last;
      }
      _doing = _Doing.panning;
      notifyListeners();
      return;
    }
    onSelect(node.id);
    _opens = at.presses == 2 ? node.id : null;
    if (locked) return;
    _doing = _Doing.moving;
    _node = node;
    _from = _last;
    _places = _board.places();
    store.beginDrag();
  }

  void _move(StagePoint at) {
    switch (_doing) {
      case _Doing.nothing:
        break;
      case _Doing.panning:
        if (_pressed != null) {
          final double dx = at.x - _from.x, dy = at.y - _from.y;
          if (dx * dx + dy * dy < 16) break;
          _pressed = null;
        }
        camera.panBy(at.x - _last.x, at.y - _last.y);
      case _Doing.moving:
        // A hand that only chooses shakes a little.
        final double dx = at.x - _from.x, dy = at.y - _from.y;
        if (!_wrote && dx * dx + dy * dy < 16) break;
        _wrote = true;
        _put(
          _node!.id,
          _node!.x + dx / camera.zoom,
          _node!.y + dy / camera.zoom,
        );
    }
    _last = (x: at.x, y: at.y);
  }

  /// The browser took the gesture away, or Escape was pressed: then nothing of
  /// it stays.
  void _release(StagePoint? at) {
    final bool moved = _doing == _Doing.moving;
    final String? opened = at == null || _wrote ? null : _opens;
    final FlowLine? played = at == null ? null : _pressed;
    _pressed = null;
    _doing = _Doing.nothing;
    _opens = null;
    if (moved) {
      store.endDrag();
      if (at == null && _wrote) store.performUndo();
    }
    notifyListeners();
    if (opened != null) onOpen(opened);
    if (played != null) onPlay(played);
  }

  void _put(String id, double x, double y) => store.updatePanel(
    store.panelDoc!.copyWith(
      positions: <String, WorkspacePanelPoint>{
        ..._places,
        id: WorkspacePanelPoint(x.roundToDouble(), y.roundToDouble()),
      },
    ),
  );

  void _hoverOver(String? id, FlowLine? line) {
    if (id == _hovered && line?.key == _pointed?.key) return;
    _hovered = id;
    _pointed = line;
    notifyListeners();
  }

  void _hold(bool space) {
    if (space == _space) return;
    _space = space;
    notifyListeners();
  }

  void _travel(StagePoint at, double dx, double dy, double zoom) {
    if (dx != 0 || dy != 0) camera.panBy(dx, dy);
    if (zoom != 1) camera.zoomAt(at.x, at.y, zoom);
  }

  /// Arrow keys go from menu to menu, with Shift they move it.
  bool key(KeyPress press) {
    if (press.control || press.meta || press.alt) return false;
    final (int, int)? way = switch (press.key) {
      BoxKey.arrowLeft => (-1, 0),
      BoxKey.arrowRight => (1, 0),
      BoxKey.arrowUp => (0, -1),
      BoxKey.arrowDown => (0, 1),
      _ => null,
    };
    if (way case (final int dx, final int dy)) return _go(dx, dy, press.shift);
    switch (press.key) {
      case BoxKey.space:
        // Held for looking around; it must not press the page down.
        return true;
      case BoxKey.escape:
        if (_doing == _Doing.moving) {
          _release(null);
          return true;
        }
        if (selected() == null) return false;
        onSelect(null);
        return true;
      case BoxKey.enter:
        final String? id = selected();
        if (id == null) return false;
        onOpen(id);
        return true;
      default:
        return false;
    }
  }

  bool _go(int dx, int dy, bool moves) {
    final FlowBoard board = _board;
    final FlowNode? node = board.byId[selected()];
    if (node == null) {
      if (moves || board.nodes.isEmpty) return false;
      onSelect(board.nodes.first.id);
      camera.show(board.nodes.first);
      return true;
    }
    if (moves) {
      if (locked) return false;
      _places = board.places();
      _put(node.id, node.x + dx * flowNudge, node.y + dy * flowNudge);
      camera.show(_board.byId[node.id]!);
      return true;
    }
    if (board.beside(node, dx: dx, dy: dy) case final FlowNode next) {
      onSelect(next.id);
      camera.show(next);
    }
    return true;
  }

  @override
  void dispose() {
    // A drag that is left open would keep every later change out of undo.
    store.endDrag();
    super.dispose();
  }
}
