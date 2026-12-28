import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:block_stage/web.dart' show StagePainter;
import 'package:gloss_editor/host/page_pictures.dart';
import 'package:gloss_editor/logic/viewport_math.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart' show HudView;
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/stage_palette.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/state/editor_store.dart' show HuiBackdropMode;
import 'package:gloss_editor/state/notifier.dart' show Listenable;
import 'package:jaspr/client.dart'
    show ClientAppBinding, Element, RenderObject, RenderObjectElement;
import 'package:web/web.dart' as web;

import 'draw/canvas_brush.dart';
import 'draw/drawn_picture.dart';
import 'draw/pictures.dart';
import 'world/world_stage.dart';
import 'world/world_textures.dart';

/// A stage on the page, with its boxes from the corner of the stage. [flat] is
/// the canvas of its world, for a browser without WebGL 2.
typedef _Shown = ({StageLayers layers, web.HTMLCanvasElement? flat});

/// Paints stages on a canvas that nobody sees. A page in the background gets
/// no frames, so what it shows is painted anew as well.
final class BrowserPagePictures implements PagePictures {
  BrowserPagePictures(this._pack, this._pictures);

  final BrowserWorldPack _pack;
  final BrowserPictures _pictures;

  /// The page itself, once it is there.
  ClientAppBinding? page;

  /// How long a picture waits for its textures.
  static const Duration _patience = Duration(seconds: 8);

  @override
  Future<PagePicture?> shown() async {
    final _Shown? first = _onPage();
    if (first == null) return null;
    return _picture(
      () => (_onPage() ?? first).layers,
      density: web.window.devicePixelRatio,
      flat: first.flat,
    );
  }

  @override
  Future<PagePicture?> stage(StageLayers Function() draw) => _picture(draw);

  Future<PagePicture?> _picture(
    StageLayers Function() draw, {
    double density = 1,
    web.HTMLCanvasElement? flat,
  }) async {
    final Stopwatch waited = Stopwatch()..start();
    final _News late = _News(_pictures.ready);
    StagePainter? painter;
    try {
      LoosePictures? loose;
      if (draw().layers.any((StageLayer each) => each is WorldLayer)) {
        painter = StagePainter.on(web.HTMLCanvasElement());
        final WorldTextures? textures = _pack.textures;
        if (painter != null && textures != null) {
          await textures.giveTo(painter.textures);
          loose = _pack.loose(painter.textures);
        } else if (flat == null) {
          return null;
        }
      }
      for (int round = 0; ; round++) {
        final Future<void> news = Future.any(<Future<void>>[
          late.next,
          ?painter?.textures.news,
        ]);
        final StageLayers layers = draw();
        for (final StageLayer each in layers.layers) {
          if (each is WorldLayer) loose?.load(each.stage.things);
        }
        final web.HTMLCanvasElement canvas = _paint(
          layers,
          density,
          painter: painter,
          flat: flat,
        );
        final Set<String> missing =
            painter?.textures.missing.toSet() ?? const <String>{};
        final bool waits = missing.isNotEmpty || _pictures.waiting;
        final Duration left = _patience - waited.elapsed;
        if (round > 0 && (!waits || left <= Duration.zero)) {
          return PagePicture(
            await _fileOf(canvas),
            canvas.width,
            canvas.height,
            missing: missing,
          );
        }
        if (waits) await news.timeout(left, onTimeout: () {});
      }
    } finally {
      late.dispose();
      painter?.dispose();
    }
  }

  static web.HTMLCanvasElement _paint(
    StageLayers layers,
    double density, {
    required StagePainter? painter,
    required web.HTMLCanvasElement? flat,
  }) {
    final double fine = <double>[
      density,
      StagePainter.widest / layers.width,
      StagePainter.highest / layers.height,
    ].reduce(math.min);
    final int width = math.max(1, (layers.width * fine).round());
    final int height = math.max(1, (layers.height * fine).round());
    final web.CanvasRenderingContext2D all = openCanvas(width, height)
      ..fillStyle = layers.background.toJS
      ..fillRect(0, 0, width, height)
      ..scale(width / layers.width, height / layers.height);
    bool blurs = false;
    for (final StageLayer layer in layers.layers) {
      if (blurs && !layer.blurs) _soften(all, layers.width, layers.height);
      blurs = layer.blurs;
      final LayerBox box = layer.box;
      final web.HTMLCanvasElement? own;
      switch (layer) {
        case WorldLayer():
          painter
            ?..resize(box.width, box.height, fine)
            ..paint(layer.frame);
          own = painter?.canvas ?? flat;
        case PaintedLayer(:final DrawnPicture picture):
          own = _painted(picture, box.width, box.height, density);
          if (picture.inverts) all.globalCompositeOperation = 'difference';
      }
      if (own != null) {
        all.drawImage(own, box.left, box.top, box.width, box.height);
      }
      all.globalCompositeOperation = 'source-over';
    }
    if (blurs) _soften(all, layers.width, layers.height);
    return all.canvas;
  }

  /// The screen of the game measures itself by [density], so this one has to
  /// be that of the page.
  static web.HTMLCanvasElement _painted(
    DrawnPicture picture,
    double width,
    double height,
    double density,
  ) {
    final web.CanvasRenderingContext2D context = openCanvas(
      math.max(1, (width * density).round()),
      math.max(1, (height * density).round()),
    )..scale(density, density);
    final CanvasBrush brush = CanvasBrush(
      context,
      viewport: HuiViewport(widthPx: width, heightPx: height),
      palette: StagePalette.resolve(HuiBackdropMode.dark, pageIsLight: false),
    )..density = density;
    picture.paint(brush, width, height);
    return context.canvas;
  }

  /// What the page does with `blur(5px) brightness(.75)`, which a canvas of
  /// Safari does not know.
  static void _soften(
    web.CanvasRenderingContext2D all,
    double width,
    double height,
  ) {
    web.HTMLCanvasElement from = all.canvas;
    for (int step = 0; step < 3; step++) {
      final web.CanvasRenderingContext2D half = openCanvas(
        math.max(1, from.width ~/ 2),
        math.max(1, from.height ~/ 2),
      );
      half.drawImage(from, 0, 0, half.canvas.width, half.canvas.height);
      from = half.canvas;
    }
    all
      ..imageSmoothingQuality = 'high'
      ..drawImage(from, 0, 0, width, height)
      ..fillStyle = 'rgba(0,0,0,.25)'.toJS
      ..fillRect(0, 0, width, height);
  }

  static Future<Uint8List> _fileOf(web.HTMLCanvasElement canvas) async {
    final Completer<web.Blob?> packed = Completer<web.Blob?>();
    void take(web.Blob? file) => packed.complete(file);
    canvas.toBlob(take.toJS, 'image/png');
    final web.Blob? file = await packed.future;
    if (file == null) throw StateError('The browser made no picture');
    return (await file.arrayBuffer().toDart).toDart.asUint8List();
  }

  // --- the page ---------------------------------------------------------------

  _Shown? _onPage() {
    final List<(Object, web.HTMLElement)> all = <(Object, web.HTMLElement)>[];
    if (page?.rootElement case final Element root) _collect(root, all);
    web.HTMLElement? anchor;
    double most = 0;
    for (final (Object _, web.HTMLElement element) in all) {
      final double area = _seen(element.getBoundingClientRect());
      if (area <= most) continue;
      anchor = element;
      most = area;
    }
    if (anchor == null) return null;
    // What lies behind a window is larger than its screen.
    final web.Element screen =
        anchor.closest('#${HudView.screen}') ?? anchor.parentElement ?? anchor;
    final web.DOMRect whole = screen.getBoundingClientRect();
    if (whole.width < 1 || whole.height < 1) return null;
    web.HTMLCanvasElement? flat;
    final List<StageLayer> layers = <StageLayer>[];
    for (final (Object what, web.HTMLElement element) in all) {
      if (!screen.contains(element)) continue;
      final web.DOMRect rect = element.getBoundingClientRect();
      final LayerBox box = (
        left: rect.left - whole.left,
        top: rect.top - whole.top,
        width: rect.width,
        height: rect.height,
      );
      final bool blurs = _isBlurred(element, screen);
      switch (what) {
        case final WorldPicture picture:
          final WorldController world = picture.world;
          flat = element.querySelector('canvas') as web.HTMLCanvasElement?;
          layers.add(
            WorldLayer(
              box,
              world.stage,
              world.rig.eye,
              world.time?.call() ?? world.clock.ticks,
              blurs: blurs,
            ),
          );
        case final DrawnPicture picture:
          layers.add(PaintedLayer(box, picture, blurs: blurs));
      }
    }
    return (
      layers: StageLayers(
        whole.width,
        whole.height,
        layers,
        background: _behind(screen),
      ),
      flat: flat,
    );
  }

  static void _collect(Element element, List<(Object, web.HTMLElement)> all) {
    final Object? what = switch (element.component) {
      WorldStage(:final WorldPicture picture) => picture,
      DrawnPictureView(:final DrawnPicture picture) => picture,
      _ => null,
    };
    if (what != null) {
      final web.HTMLElement? node = _nodeOf(element);
      if (node != null) all.add((what, node));
      return;
    }
    element.visitChildren((Element child) => _collect(child, all));
  }

  static web.HTMLElement? _nodeOf(Element element) {
    if (element case RenderObjectElement(
      renderObject: RenderObject(:final web.HTMLElement node),
    )) {
      return node;
    }
    web.HTMLElement? found;
    element.visitChildren((Element child) => found ??= _nodeOf(child));
    return found;
  }

  /// How much of [box] lies in the window.
  static double _seen(web.DOMRect box) {
    final double wide =
        math.min(box.right, web.window.innerWidth) - math.max(box.left, 0);
    final double high =
        math.min(box.bottom, web.window.innerHeight) - math.max(box.top, 0);
    return wide <= 0 || high <= 0 ? 0 : wide * high;
  }

  static bool _isBlurred(web.Element element, web.Element screen) {
    for (
      web.Element? each = element;
      each != null && each != screen;
      each = each.parentElement
    ) {
      if (web.window.getComputedStyle(each).filter != 'none') return true;
    }
    return false;
  }

  /// The first color under [element] that nothing shines through.
  static String _behind(web.Element element) {
    for (web.Element? each = element; each != null; each = each.parentElement) {
      final String color = web.window.getComputedStyle(each).backgroundColor;
      if (!color.startsWith('rgba(') && color != 'transparent') return color;
    }
    return '#000000';
  }
}

/// Waits for the next word of a [Listenable] again and again.
final class _News {
  _News(this._source) {
    _source.addListener(_tell);
  }

  final Listenable _source;
  Completer<void> _next = Completer<void>();

  Future<void> get next => _next.future;

  void _tell() {
    _next.complete();
    _next = Completer<void>();
  }

  void dispose() => _source.removeListener(_tell);
}
