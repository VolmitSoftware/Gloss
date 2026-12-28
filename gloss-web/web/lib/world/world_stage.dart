import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart' show Widget;
import 'package:arcane_ui_jaspr/arcane_ui_jaspr.dart' show KeptNode;
import 'package:block_stage/block_stage.dart' show StageFrame;
import 'package:block_stage/web.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/stage_pictures.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_stage_view.dart' show WorldStageView;
import 'package:jaspr/dom.dart' as dom;
import 'package:jaspr/jaspr.dart';
import 'package:web/web.dart' as web;

import '../draw/frames.dart';
import '../draw/pictures.dart';
import '../draw/stage_listener.dart';
import 'flat_world.dart';
import 'world_marks.dart';
import 'world_textures.dart';

/// Draws a [WorldPicture] on a canvas, and lays over it what is no part of the
/// world.
///
/// Without WebGL 2 a still picture stands behind the things, which are flat
/// then.
class WorldStage extends StatefulComponent {
  const WorldStage(
    this.picture,
    this.pack,
    this.pictures,
    this.render, {
    super.key,
  });

  final WorldPicture picture;
  final BrowserWorldPack pack;
  final BrowserPictures pictures;

  /// Makes a component of a label.
  final Component Function(Widget) render;

  @override
  State<WorldStage> createState() => _WorldStageState();
}

class _WorldStageState extends State<WorldStage> {
  final GlobalNodeKey<web.HTMLElement> _host = GlobalNodeKey<web.HTMLElement>();
  final WorldMarks _marks = WorldMarks();

  final web.HTMLCanvasElement _canvas = web.HTMLCanvasElement();
  StagePainter? _painter;
  StageLoop? _loop;
  LoosePictures? _loose;
  FlatWorld? _flat;
  StageListener? _listener;
  void Function()? _stopSize;
  double _width = 0, _height = 0;
  bool _dressed = false, _shown = false;

  /// Whether the last build had a sky.
  bool _hasSky = true;

  WorldController get _world => component.picture.world;

  @override
  void initState() {
    super.initState();
    _world.addListener(_onWorld);
    component.pack.addListener(_onPack);
    component.pictures.ready.addListener(_onWorld);
  }

  @override
  void didUpdateComponent(WorldStage oldComponent) {
    super.didUpdateComponent(oldComponent);
    final WorldController before = oldComponent.picture.world;
    if (!identical(before, _world)) {
      before.removeListener(_onWorld);
      _world
        ..addListener(_onWorld)
        ..webGlAvailable = before.webGlAvailable;
      if (_width > 0) _world.resize(_width, _height);
    }
    _listener?.follow();
    context.binding.addPostFrameCallback(_place);
    _onWorld();
  }

  @override
  void dispose() {
    _world.removeListener(_onWorld);
    component.pack.removeListener(_onPack);
    component.pictures.ready.removeListener(_onWorld);
    _stopSize?.call();
    _listener?.dispose();
    _flat?.dispose();
    _loop?.dispose();
    _painter?.dispose();
    super.dispose();
  }

  web.Element _make() {
    _canvas.style
      ..display = 'block'
      ..position = 'absolute'
      ..inset = '0'
      ..width = '100%'
      ..height = '100%';
    return _canvas;
  }

  void _attach(web.Element _) {
    final web.HTMLElement host = _host.currentNode!;
    _listener = StageListener(
      host,
      () => component.picture.input,
      onDone: _point,
    );
    _painter = StagePainter.on(_canvas);
    _stopSize = watchSize(host, (double width, double height) {
      if (width == _width && height == _height) return;
      _width = width;
      _height = height;
      // The world tells its listeners, which build.
      Timer.run(() {
        if (!mounted) return;
        _world.resize(width, height);
        _loop?.resize(width, height);
        _onWorld();
      });
    });
    if (_painter == null) {
      _flat = FlatWorld(_canvas, component.pictures, _after);
      Timer.run(() {
        if (mounted) _world.webGlAvailable = false;
      });
    }
    _onPack();
  }

  void _onPack() {
    final WorldTextures? textures = component.pack.textures;
    final StagePainter? painter = _painter;
    if (textures == null || painter == null || _dressed) return;
    _dressed = true;
    unawaited(
      textures.giveTo(painter.textures).then((_) {
        if (!mounted) return;
        _loose = component.pack.loose(painter.textures)
          ..load(_world.stage.things);
        _loop = StageLoop(
          painter: painter,
          stage: _world.stage,
          rig: _world.rig,
          clock: _world.clock,
          before: _before,
          after: _after,
        )..resize(_width, _height);
      }),
    );
  }

  /// The world changed: what stands in it, its camera, or its size.
  void _onWorld() {
    if (!mounted) return;
    if ((_world.stage.sky != null) != _hasSky) setState(() {});
    _flat?.show(_world);
    _loose?.load(_world.stage.things);
    _loop
      ?..stage = _world.stage
      ..rig = _world.rig
      ..clock = _world.clock
      ..touch();
  }

  bool _before(double _) {
    if (_world.time?.call() case final double ticks) _world.clock.seek(ticks);
    return false;
  }

  void _after(StageFrame frame) {
    _world
      ..seen = frame
      ..frames += 1;
    _canvas.setAttribute('data-frames', '${_world.frames}');
    _place();
    _point();
    // The still picture under the canvas goes.
    if (!_shown && _flat == null) setState(() => _shown = true);
  }

  /// Gives the pointer the shape the stage wants.
  void _point() {
    final StageCursor? cursor = component.picture.cursor?.call();
    final web.HTMLElement? host = _host.currentNode;
    if (host == null) return;
    final String name = cursor == null ? '' : cursorName(cursor);
    if (host.style.cursor != name) host.style.cursor = name;
  }

  /// Moves what lies over the canvas along, without building it.
  void _place() {
    if (!mounted) return;
    if (_world.seen case final StageFrame frame) {
      _marks.place(component.picture.marks, frame);
    }
  }

  static const Map<String, String> _fills = <String, String>{
    'position': 'absolute',
    'inset': '0',
  };

  @override
  Component build(BuildContext context) {
    final WorldPicture picture = component.picture;
    final bool takes = !picture.input.isEmpty;
    final bool keys = picture.input.onKey != null;
    _hasSky = _world.stage.sky != null;
    return dom.div(
      key: _host,
      styles: dom.Styles(
        raw: <String, String>{
          ..._fills,
          'overflow': 'hidden',
          if (_hasSky) 'background': '#c0d8ff',
          if (takes) ...<String, String>{
            'touch-action': 'none',
            'user-select': 'none',
          },
        },
      ),
      id: keys ? WorldStageView.keys : null,
      attributes: <String, String>{
        'role': keys ? 'application' : 'group',
        'aria-label': picture.label,
        if (keys) 'tabindex': '0',
      },
      <Component>[
        if (!_shown && _hasSky && picture.stills)
          dom.img(
            key: const ValueKey<String>('still'),
            src: worldStillAsset,
            alt: '',
            attributes: const <String, String>{'draggable': 'false'},
            styles: const dom.Styles(
              raw: <String, String>{
                ..._fills,
                'width': '100%',
                'height': '100%',
                'object-fit': 'cover',
              },
            ),
          ),
        KeptNode(
          _make,
          onShown: _attach,
          key: const ValueKey<String>('ground'),
        ),
        if (picture.marks.isNotEmpty) _marks.build(picture.marks),
      ],
    );
  }
}
