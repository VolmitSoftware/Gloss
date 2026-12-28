import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;

import '../../l10n/hui_localizations.dart';
import '../../logic/preview_card_edit.dart';
import '../../logic/preview_card_scene.dart';
import '../../logic/viewport_math.dart' show shouldPanCanvasGesture;
import '../../model/preview_doc.dart';
import '../../stage/slots.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'card_camera.dart';
import 'card_edges.dart';
import 'card_painter.dart';
import 'card_target_row.dart' show CardPick;
import 'open_card.dart';

/// How far beside a grip a press still takes it.
const double _gripSlack = 3;
const double _gripSlackTouch = 14;

/// The same for a line of the frame.
const double _edgeSlack = 4;
const double _edgeSlackTouch = 12;

/// How far an arrow key moves an element, in pixels of the card. With Shift
/// it is half a slot.
const int previewNudge = 1;
const int previewNudgeFar = 8;

enum _Doing { nothing, panning, moving, sizing, edging }

/// What the pointer and the keys do with the elements of a card: choose, move,
/// resize, look around. One gesture is one step of undo.
final class CardHand extends ChangeNotifier {
  CardHand({
    required this.store,
    required this.run,
    required this.camera,
    required this.painter,
    required this.pick,
    required this.write,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onDelete,
  });

  final EditorStore store;
  final OpenCard run;
  final CardCamera camera;
  final CardPainter painter;
  final CardPick pick;

  /// Writes a setting of the frame.
  final void Function(String key, int value) write;

  /// The place of the open element in the document, or null.
  final int? Function() selected;
  final void Function(int? element) onSelect;

  /// Opens the settings of the selected element.
  final void Function() onOpen, onDelete;

  bool locked = false;

  /// A box of the scene that the pointer is over.
  int? get hovered => _doing == _Doing.nothing ? _hovered : null;
  int? _hovered;

  /// What the caption says: where the element is, or why it stays there.
  String? get says => _says;
  String? _says;

  _Doing _doing = _Doing.nothing;
  bool _space = false;
  bool _wrote = false;

  /// A second press opens the element once it is let go, as it can also begin
  /// a drag.
  bool _opens = false;
  int _element = -1;
  PreviewHandle _grip = PreviewHandle.bottomRight;
  PreviewBox? _box;
  PreviewPoint _from = const PreviewPoint(0, 0);
  ({double x, double y}) _grab = (x: 0, y: 0);
  ({double x, double y}) _last = (x: 0, y: 0);

  StageInput get input => StageInput(
    onPress: _press,
    onMove: _move,
    onHover: _hover,
    onRelease: _release,
    onLeave: _leave,
    onTravel: (StagePoint at, double dx, double dy, double zoom) =>
        _travel(at, dx, dy, zoom),
    onKey: key,
    onDown: (Set<String> down) => _hold(down.contains('space')),
  );

  StageCursor get cursor => switch (_doing) {
    _Doing.panning => StageCursor.grabbing,
    _Doing.moving => StageCursor.move,
    _Doing.sizing => _cursorOf(_grip),
    _Doing.edging => _cursorAlong(_edge!),
    _Doing.nothing when pick.waits => StageCursor.crosshair,
    _Doing.nothing when _space => StageCursor.grab,
    _Doing.nothing => switch (_over) {
      final PreviewHandle grip => _cursorOf(grip),
      null => switch (_edge) {
        final CardEdge edge => _cursorAlong(edge),
        null => _hovered == null ? StageCursor.arrow : StageCursor.pointer,
      },
    },
  };

  static StageCursor _cursorAlong(CardEdge edge) => edge.isUpright
      ? StageCursor.resizeHorizontal
      : StageCursor.resizeVertical;
  PreviewHandle? _over;

  /// The line of the frame under the pointer, or the one that is dragged.
  CardEdge? get edge => _doing == _Doing.edging
      ? _edges.where((CardEdge edge) => edge.key == _edge?.key).firstOrNull
      : _doing == _Doing.nothing
      ? _edge
      : null;
  CardEdge? _edge;

  List<CardEdge> get _edges => locked
      ? const <CardEdge>[]
      : cardEdges(run.scene, store.previewDoc?.card);

  CardEdge? _edgeAt(StagePoint at) {
    final ({double x, double y}) card = cardPoint(at);
    final double slack =
        (at.touch ? _edgeSlackTouch : _edgeSlack) / camera.view.zoom;
    CardEdge? nearest;
    double least = slack;
    for (final CardEdge edge in _edges) {
      final double far = edge.farFrom(card.x, card.y);
      if (far <= least) (nearest, least) = (edge, far);
    }
    return nearest;
  }

  static StageCursor _cursorOf(PreviewHandle grip) => switch (grip) {
    PreviewHandle.topLeft ||
    PreviewHandle.bottomRight => StageCursor.resizeDown,
    PreviewHandle.topRight || PreviewHandle.bottomLeft => StageCursor.resizeUp,
  };

  // --- what is where ------------------------------------------------------------

  HuiPreviewElement? _elementAt(int? index) {
    final List<HuiPreviewElement>? elements = store.previewDoc?.elements;
    return elements == null ||
            index == null ||
            index < 0 ||
            index >= elements.length
        ? null
        : elements[index];
  }

  PreviewBox _boxOf(int item) => previewItemBox(
    run.scene.items[item],
    labelWidth:
        item < painter.labelWidths.length && painter.labelWidths[item] > 0
        ? painter.labelWidths[item]
        : null,
  );

  /// The grips of the selected element, on the first box that it draws: a
  /// repeated element has one size.
  List<PreviewHandleSpot> get grips {
    final int? index = selected();
    final HuiPreviewElement? element = _elementAt(index);
    if (locked || element == null || previewResizeRefusal(element) != null) {
      return const <PreviewHandleSpot>[];
    }
    final List<int> items = previewItemsForElement(run.scene, index!);
    return items.isEmpty
        ? const <PreviewHandleSpot>[]
        : previewHandleSpots(_boxOf(items.first));
  }

  PreviewHandle? _gripAt(StagePoint at) {
    final double slack = cardGripPx + (at.touch ? _gripSlackTouch : _gripSlack);
    for (final PreviewHandleSpot grip in grips) {
      if ((camera.view.toScreenX(grip.x) - at.x).abs() <= slack &&
          (camera.view.toScreenY(grip.y) - at.y).abs() <= slack) {
        return grip.handle;
      }
    }
    return null;
  }

  ({double x, double y}) cardPoint(StagePoint at) =>
      (x: camera.view.toCardX(at.x), y: camera.view.toCardY(at.y));

  int? _itemAt(StagePoint at, {bool chrome = false}) {
    final ({double x, double y}) card = cardPoint(at);
    return previewHitTestItem(
      run.scene,
      card.x,
      card.y,
      labelWidths: painter.labelWidths,
      chrome: chrome,
    );
  }

  /// The element under a point, or null.
  int? elementAt(StagePoint at) {
    final int? item = _itemAt(at);
    return item == null ? null : previewElementIndexOf(run.scene, item);
  }

  // --- the pointer --------------------------------------------------------------

  void _press(StagePoint at) {
    if (at.button > 1) return;
    _say(null);
    _last = (x: at.x, y: at.y);
    _wrote = false;
    if (pick.waits && at.button == 0 && !_space) {
      // The frame counts as well, and is only behind the elements.
      final int? item = _itemAt(at) ?? _itemAt(at, chrome: true);
      if (item != null) pick.take(item);
      return;
    }
    final PreviewHandle? grip = _gripAt(at);
    final int? element = elementAt(at);
    final CardEdge? edge = grip != null || element != null || _space
        ? null
        : _edgeAt(at);
    if (edge != null && at.button == 0) {
      _doing = _Doing.edging;
      _edge = edge;
      _grab = cardPoint(at);
      store.beginDrag();
      _say(_edgeWords(edge, edge.now));
      return;
    }
    if (shouldPanCanvasGesture(
      pointerType: at.touch ? 'touch' : 'mouse',
      button: at.button,
      spaceHeld: _space,
      hasTarget: grip != null || element != null,
    )) {
      _doing = _Doing.panning;
      return;
    }
    if (grip != null) {
      _opens = at.presses == 2;
      _startSizing(grip);
      return;
    }
    onSelect(element);
    if (element == null) return;
    _opens = at.presses == 2;
    _startMoving(element, at);
  }

  void _startMoving(int index, StagePoint at) {
    final HuiPreviewElement? element = _elementAt(index);
    if (element == null || locked) return;
    if (previewMoveRefusal(element) != null) {
      _say(huiText('Placed by an expression'));
      return;
    }
    _doing = _Doing.moving;
    _element = index;
    _from = PreviewPoint(
      previewConstantInt(element.x),
      previewConstantInt(element.y),
    );
    _grab = cardPoint(at);
    store.beginDrag();
    _say(_place(_from));
  }

  void _startSizing(PreviewHandle grip) {
    final int? index = selected();
    if (index == null) return;
    _doing = _Doing.sizing;
    _element = index;
    _grip = grip;
    // The opposite corner stays where it is now, however far the drag goes.
    _box = _boxOf(previewItemsForElement(run.scene, index).first);
    store.beginDrag();
  }

  void _move(StagePoint at) {
    switch (_doing) {
      case _Doing.nothing:
        break;
      case _Doing.panning:
        camera.panBy(at.x - _last.x, at.y - _last.y);
      case _Doing.moving:
        final ({double x, double y}) card = cardPoint(at);
        _moveTo(
          previewMoveFrom(
            _from,
            dxCard: card.x - _grab.x,
            dyCard: card.y - _grab.y,
          ),
        );
      case _Doing.sizing:
        _sizeTo(cardPoint(at));
      case _Doing.edging:
        _edgeTo(cardPoint(at));
    }
    _last = (x: at.x, y: at.y);
  }

  void _edgeTo(({double x, double y}) card) {
    // The line as it was when the drag began.
    final CardEdge edge = _edge!;
    final int next = edge.dragged(
      fromX: _grab.x,
      fromY: _grab.y,
      x: card.x,
      y: card.y,
    );
    if (!_wrote && next == edge.now) return;
    _wrote = true;
    write(edge.key, next);
    _say(_edgeWords(edge, next));
  }

  static String _edgeWords(CardEdge edge, int value) =>
      '${edge.label.text} $value';

  void _moveTo(PreviewPoint to) {
    final HuiPreviewElement? element = _elementAt(_element);
    if (element == null) return;
    if (previewConstantInt(element.x) == to.x &&
        previewConstantInt(element.y) == to.y) {
      return;
    }
    _wrote = true;
    store.editPreviewElement(_element, 'move element', (HuiPreviewElement it) {
      it
        ..x = to.x
        ..y = to.y;
    });
    _say(_place(to));
  }

  void _sizeTo(({double x, double y}) card) {
    final HuiPreviewElement? element = _elementAt(_element);
    final PreviewBox? box = _box;
    if (element == null || box == null) return;
    final PreviewResize? next = previewResizeTarget(
      element: element,
      box: box,
      handle: _grip,
      cardX: card.x,
      cardY: card.y,
    );
    if (next == null) return;
    if (previewConstantInt(element.x) == next.x &&
        previewConstantInt(element.y) == next.y &&
        previewConstantInt(element.size, fallback: -1) == (next.size ?? -1) &&
        previewConstantInt(element.width, fallback: -1) == (next.width ?? -1) &&
        previewConstantInt(element.height, fallback: -1) ==
            (next.height ?? -1)) {
      return;
    }
    _wrote = true;
    store.editPreviewElement(_element, 'resize element', (
      HuiPreviewElement it,
    ) {
      it
        ..x = next.x
        ..y = next.y
        ..width = next.width ?? it.width
        ..height = next.height ?? it.height
        ..size = next.size ?? it.size;
    });
    _say(
      '${_place(PreviewPoint(next.x, next.y))}   '
      '${next.size == null ? huiText('{width} × {height}', <String, Object?>{'width': next.width, 'height': next.height}) : huiText('size {size}', <String, Object?>{'size': next.size})}',
    );
  }

  static String _place(PreviewPoint at) => 'x ${at.x}   y ${at.y}';

  /// Null when the browser took the gesture away, or a second finger came.
  /// Then nothing of it stays.
  void _release(StagePoint? at) {
    final bool edits = _doing != _Doing.nothing && _doing != _Doing.panning;
    final bool opens = _opens && at != null && !_wrote;
    _doing = _Doing.nothing;
    _opens = false;
    if (edits) {
      store.endDrag();
      if (at == null && _wrote) store.performUndo();
      _say(null);
    } else {
      notifyListeners();
    }
    if (opens) onOpen();
  }

  void _hover(StagePoint at) {
    final PreviewHandle? over = _gripAt(at);
    if (over != _over) {
      _over = over;
      notifyListeners();
    }
    final int? item = _itemAt(at);
    final CardEdge? edge = over != null || item != null || pick.waits
        ? null
        : _edgeAt(at);
    if (edge?.key != _edge?.key) {
      _edge = edge;
      notifyListeners();
    } else {
      _edge = edge;
    }
    _hoverOver(item);
  }

  void _leave() {
    if (_edge != null && _doing == _Doing.nothing) {
      _edge = null;
      notifyListeners();
    }
    _hoverOver(null);
  }

  void _hoverOver(int? item) {
    if (item == _hovered) return;
    _hovered = item;
    notifyListeners();
  }

  void _hold(bool space) {
    if (space == _space) return;
    _space = space;
    notifyListeners();
  }

  double _pinched = 1;

  /// The zoom goes in steps: one for a turn of the wheel, and one each time
  /// that two fingers are a third further apart.
  void _travel(StagePoint at, double dx, double dy, double zoom) {
    if (dx != 0 || dy != 0) camera.panBy(dx, dy);
    if (!at.touch) {
      if (zoom != 1) camera.zoomAt(at.x, at.y, zoom);
      return;
    }
    _pinched *= zoom;
    if (_pinched < 1.33 && _pinched > 0.75) return;
    camera.zoomAt(at.x, at.y, _pinched);
    _pinched = 1;
  }

  // --- the keys -------------------------------------------------------------------

  bool key(KeyPress press) {
    if (press.control || press.meta || press.alt) return false;
    final int far = press.shift ? previewNudgeFar : previewNudge;
    switch (press.key) {
      case BoxKey.arrowLeft:
        return _nudge(-far, 0);
      case BoxKey.arrowRight:
        return _nudge(far, 0);
      case BoxKey.arrowUp:
        return _nudge(0, far);
      case BoxKey.arrowDown:
        return _nudge(0, -far);
      case BoxKey.space:
        // Held for looking around; it must not press the page down.
        return true;
      case BoxKey.escape:
        if (_doing != _Doing.nothing && _doing != _Doing.panning) {
          _release(null);
          return true;
        }
        if (pick.waits) {
          pick.stop();
          return true;
        }
        if (selected() == null) return false;
        onSelect(null);
        _say(null);
        return true;
      case BoxKey.enter:
        if (selected() == null) return false;
        onOpen();
        return true;
      case BoxKey.delete || BoxKey.backspace:
        if (selected() == null || locked) return false;
        onDelete();
        return true;
      default:
        return false;
    }
  }

  bool _nudge(int dx, int dy) {
    final int? index = selected();
    final HuiPreviewElement? element = _elementAt(index);
    if (element == null || locked) return false;
    if (previewMoveRefusal(element) != null) {
      _say(huiText('Placed by an expression'));
      return true;
    }
    final PreviewPoint to = previewMoveTarget(
      element,
      dxCard: dx.toDouble(),
      dyCard: dy.toDouble(),
    );
    store.editPreviewElement(index!, 'move element', (HuiPreviewElement it) {
      it
        ..x = to.x
        ..y = to.y;
    });
    _say(_place(to));
    return true;
  }

  void _say(String? words) {
    if (words == _says) {
      notifyListeners();
      return;
    }
    _says = words;
    notifyListeners();
  }

  /// Another element was opened from somewhere else.
  void forget() {
    if (_doing != _Doing.nothing && _doing != _Doing.panning) return;
    _says = null;
  }

  @override
  void dispose() {
    // A drag that is left open would keep every later change out of undo.
    store.endDrag();
    super.dispose();
  }
}

/// Why the size of [element] cannot be dragged, for the caption.
String? cardSizeNote(HuiPreviewElement element) =>
    element.type == 'label' ||
        previewResizeRefusal(element) == null ||
        previewMoveRefusal(element) != null
    ? null
    : huiText('Sized by an expression');

/// The bounds that the view is fitted to.
PreviewBox? cardBounds(PreviewCardScene scene, CardPainter painter) =>
    previewSceneBounds(scene, labelWidths: painter.labelWidths);
