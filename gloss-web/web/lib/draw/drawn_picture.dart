import 'package:arcane_ui_jaspr/arcane_ui_jaspr.dart' show KeptNode;
import 'package:gloss_editor/logic/viewport_math.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/stage_palette.dart';
import 'package:gloss_editor/state/editor_store.dart' show HuiBackdropMode;
import 'package:jaspr/dom.dart' as dom;
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import 'canvas_brush.dart';
import 'frames.dart';
import 'stage_listener.dart';

/// Paints a [DrawnPicture] on a canvas of its own.
class DrawnPictureView extends StatefulComponent {
  const DrawnPictureView(this.picture, {super.key});

  final DrawnPicture picture;

  @override
  State<DrawnPictureView> createState() => _DrawnPictureViewState();
}

class _DrawnPictureViewState extends State<DrawnPictureView> {
  final GlobalNodeKey<web.HTMLElement> _host = GlobalNodeKey<web.HTMLElement>();
  late final Frames _frames = Frames(_paint);

  final web.HTMLCanvasElement _canvas = web.HTMLCanvasElement();
  CanvasBrush? _brush;
  StageListener? _listener;
  void Function()? _stopSize;
  double _width = 0, _height = 0, _density = 0;

  DrawnPicture get _picture => component.picture;

  @override
  void initState() {
    super.initState();
    _picture.repaint.addListener(_frames.ask);
  }

  @override
  void didUpdateComponent(DrawnPictureView oldComponent) {
    super.didUpdateComponent(oldComponent);
    if (!identical(oldComponent.picture.repaint, _picture.repaint)) {
      oldComponent.picture.repaint.removeListener(_frames.ask);
      _picture.repaint.addListener(_frames.ask);
    }
    _frames.ask();
  }

  @override
  void dispose() {
    _picture.repaint.removeListener(_frames.ask);
    _frames.dispose();
    _stopSize?.call();
    _listener?.dispose();
    super.dispose();
  }

  web.Element _make() {
    _canvas.style
      ..display = 'block'
      ..width = '100%'
      ..height = '100%';
    return _canvas;
  }

  void _attach(web.Element _) {
    final web.HTMLElement host = _host.currentNode!;
    _listener = StageListener(host, () => _picture.input, onDone: _point);
    _stopSize = watchSize(host, (double width, double height) {
      if (width == _width && height == _height) return;
      _width = width;
      _height = height;
      _frames.ask();
    });
    _frames.ask();
  }

  bool _paint() {
    if (_width <= 0 || _height <= 0) return false;
    final web.HTMLCanvasElement canvas = _canvas;
    final double density = web.window.devicePixelRatio;
    final int width = (_width * density).round();
    final int height = (_height * density).round();
    CanvasBrush? brush = _brush;
    if (brush == null ||
        canvas.width != width ||
        canvas.height != height ||
        density != _density) {
      canvas
        ..width = width
        ..height = height;
      _density = density;
      final web.CanvasRenderingContext2D? context =
          canvas.getContext('2d') as web.CanvasRenderingContext2D?;
      if (context == null) return false;
      context.scale(density, density);
      brush = _brush = CanvasBrush(
        context,
        viewport: HuiViewport(widthPx: _width, heightPx: _height),
        palette: StagePalette.resolve(HuiBackdropMode.dark, pageIsLight: false),
      )..density = density;
    }
    brush
      ..clear()
      ..save();
    _picture.paint(brush, _width, _height);
    brush.restore();
    _point();
    return false;
  }

  /// Gives the pointer the shape the picture wants.
  void _point() {
    final StageCursor? cursor = _picture.cursor?.call();
    final web.HTMLElement? host = _host.currentNode;
    if (host == null) return;
    final String name = cursor == null ? '' : cursorName(cursor);
    if (host.style.cursor != name) host.style.cursor = name;
  }

  @override
  Component build(BuildContext context) {
    final DrawnPicture picture = _picture;
    final bool takes = !picture.input.isEmpty;
    final bool keys = picture.input.onKey != null;
    return dom.div(
      key: _host,
      styles: dom.Styles(
        raw: <String, String>{
          'position': 'absolute',
          'inset': '0',
          'overflow': 'hidden',
          if (!takes) 'pointer-events': 'none',
          if (takes) 'touch-action': 'none',
          if (takes) 'user-select': 'none',
          if (picture.inverts) 'mix-blend-mode': 'difference',
        },
      ),
      attributes: <String, String>{
        if (picture.label.isEmpty) 'aria-hidden': 'true',
        if (picture.label.isNotEmpty) ...<String, String>{
          'role': keys ? 'application' : 'img',
          'aria-label': picture.label,
        },
        if (keys) 'tabindex': '0',
      },
      <Component>[KeptNode(_make, onShown: _attach)],
    );
  }
}
