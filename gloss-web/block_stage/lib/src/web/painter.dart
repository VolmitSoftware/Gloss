import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../camera/eye.dart';
import '../ground/ground.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../particles/particle_field.dart';
import '../sky/stage_sky.dart';
import '../stage/draws.dart';
import '../stage/stage.dart';
import '../stage/stage_frame.dart';
import '../stage/things.dart';
import 'flat_pass.dart';
import 'gl.dart';
import 'mesh_pass.dart';
import 'meshes.dart';
import 'outline_pass.dart';
import 'shot.dart';
import 'sky_pass.dart';
import 'stage_picture.dart';
import 'targets.dart';
import 'textures.dart';

/// How the client lights the picture of an item in a window.
enum ItemLight {
  /// A flat sprite.
  flat,

  /// A block or another solid model.
  solid,

  /// A figure in a window.
  figure,
}

/// Puts frames of a stage on a canvas.
final class StagePainter {
  StagePainter._(this.canvas, this._gl) : textures = StageTextures(_gl) {
    _passes = _Passes(_gl);
    canvas
      ..addEventListener('webglcontextlost', _onLost)
      ..addEventListener('webglcontextrestored', _onBack);
  }

  /// Null where the browser has no WebGL 2.
  static StagePainter? on(web.HTMLCanvasElement canvas) {
    final JSObject? gl = canvas.getContext(
      'webgl2',
      <String, Object>{
        'alpha': true,
        'antialias': false,
        'depth': false,
        'premultipliedAlpha': true,
      }.jsify(),
    );
    return gl == null ? null : StagePainter._(canvas, gl as Gl);
  }

  final web.HTMLCanvasElement canvas;
  final Gl _gl;
  final StageTextures textures;
  late _Passes _passes;
  bool _lost = false;

  /// Called when a lost picture has to be painted again.
  void Function()? onReturn;

  late final JSExportedDartFunction<void Function(web.Event)> _onLost =
      _lose.toJS;

  late final JSExportedDartFunction<void Function(web.Event)> _onBack =
      _comeBack.toJS;

  void _lose(web.Event event) {
    event.preventDefault();
    _lost = true;
  }

  void _comeBack(web.Event event) {
    textures.forget();
    _passes = _Passes(_gl);
    _lost = false;
    onReturn?.call();
  }

  bool get lost => _lost;

  /// Samples for each pixel, and how much of the full size is drawn.
  int samples = 4;
  double fineness = 1;

  double _density = 1;

  /// Pixels of the canvas for one of the page.
  double get density => _density * fineness;

  /// Tells how big the canvas is on the page, and how many pixels the screen
  /// has for one of the page.
  void resize(double width, double height, double density) {
    _density = density;
    final int wide = math.max(1, (width * this.density).round());
    final int high = math.max(1, (height * this.density).round());
    if (canvas.width != wide) canvas.width = wide;
    if (canvas.height != high) canvas.height = high;
  }

  /// Whether a picture would not hold up the page.
  bool get ready => _passes.ready;

  /// The last picture left something out, so another one has to follow.
  bool get unfinished => _unfinished;
  bool _unfinished = false;

  /// A [quick] picture is there sooner: the first ones have no clouds, sun,
  /// moon and stars, and new textures flicker far away. See [unfinished].
  void paint(StageFrame frame, {bool quick = false}) {
    if (_lost) return;
    final bool first = !_passes.painted;
    final bool bare = quick && (first || !_passes.sky.ready);
    _passes.painted = true;
    _fill(
      _passes.target,
      frame,
      canvas.width,
      canvas.height,
      samples,
      quick: quick,
      bare: bare,
    );
    _passes.target.show();
    _passes.buffers.tidy();
    _unfinished = bare || textures.unfinished;
    if (first) _passes.startLater();
  }

  void _fill(
    SampledTarget target,
    StageFrame frame,
    int wide,
    int high,
    int samples, {
    bool quick = false,
    bool bare = false,
  }) {
    textures.begin(quick: quick);
    final Shot shot = Shot(_gl, textures, frame, wide, high, bare: bare);
    final List<MeshDraw> glowing = <MeshDraw>[
      for (final MeshDraw draw in frame.solids.followedBy(frame.mixed))
        if (draw.glow != null) draw,
    ];
    _lamps(frame.lights);
    if (glowing.isNotEmpty) {
      _passes.outline.prepare(shot, glowing, _passes.meshes);
    }
    target.begin(wide, high, samples);
    _draw(shot, glows: glowing.isNotEmpty);
  }

  /// The largest [picture], in pixels.
  static const int widest = 1920, highest = 1080;

  /// A picture of any stage as a file, [density] pixels for one of [width] and
  /// [height]. The canvas keeps its size and what it shows. Waits for the
  /// textures the stage needs, but no longer than [patience].
  Future<StagePicture> picture(
    Stage stage, {
    required Eye eye,
    required double time,
    double width = 1280,
    double height = 720,
    double density = 1,
    Duration patience = const Duration(seconds: 10),
  }) => pictureOf(
    () => StageFrame.of(
      stage,
      eye: eye,
      time: time,
      width: width,
      height: height,
    ),
    density: density,
    patience: patience,
  );

  /// As [picture], for a frame the caller makes. It is asked again after each
  /// texture that comes, since figures may have come with it.
  Future<StagePicture> pictureOf(
    StageFrame Function() make, {
    double density = 1,
    Duration patience = const Duration(seconds: 10),
  }) async {
    final Stopwatch waited = Stopwatch()..start();
    while (true) {
      final Future<void> news = textures.news;
      final Duration left = patience - waited.elapsed;
      final bool late = left <= Duration.zero;
      if (!_lost) {
        final StageFrame frame = make();
        final int wide = math.max(1, (frame.width * density).round());
        final int high = math.max(1, (frame.height * density).round());
        RangeError.checkValueInInterval(wide, 1, widest, 'width');
        RangeError.checkValueInInterval(high, 1, highest, 'height');
        final SampledTarget aside = _passes.aside;
        _fill(aside, frame, wide, high, 4);
        final Set<String> missing = textures.missing.toSet();
        final bool done = missing.isEmpty || late;
        final Uint8List? pixels = done ? aside.read(_passes.asideFlat) : null;
        // A large picture is rare, so its memory is not kept.
        aside.dispose();
        _passes.asideFlat.dispose();
        if (pixels != null) {
          final Uint8List png = await packPng(pixels, wide, high);
          return StagePicture(png, wide, high, missing);
        }
      } else if (late) {
        throw StateError('The browser took the graphics away');
      }
      await news.timeout(left, onTimeout: () {});
    }
  }

  /// Draws one figure without a world into [into], a square. The figure lies
  /// between -0.5 and 0.5 with its front towards +Z.
  void icon(
    Figure figure,
    web.HTMLCanvasElement into, {
    ItemLight light = ItemLight.flat,
  }) {
    if (_lost) return;
    final int side = into.width;
    final int large = side * 2;
    final StageFrame frame = StageFrame.of(
      Stage()..put(figure),
      eye: const Eye.flat(Vector3(0, 0, 10), tall: 1, yaw: 180),
      time: 0,
      width: side.toDouble(),
      height: side.toDouble(),
    );
    textures.begin();
    final Shot shot = Shot(_gl, textures, frame, large, large);
    _lamps(frame.lights);
    _passes.aside.begin(large, large, 4);
    _draw(shot, lamps: _iconLamps[light], hard: true);
    final Uint8List pixels = _passes.aside.read(_passes.asideFlat);
    final Uint8ClampedList small = Uint8ClampedList(side * side * 4);
    for (int y = 0; y < side; y++) {
      for (int x = 0; x < side; x++) {
        // The rows come from the bottom up.
        final int a = ((large - 1 - y * 2) * large + x * 2) * 4;
        final int b = a - large * 4;
        final int at = (y * side + x) * 4;
        int sum(int c) =>
            pixels[a + c] +
            pixels[a + 4 + c] +
            pixels[b + c] +
            pixels[b + 4 + c];
        final int alpha = sum(3);
        if (alpha == 0) continue;
        for (int c = 0; c < 3; c++) {
          small[at + c] = (sum(c) * 255 / alpha).round();
        }
        small[at + 3] = (alpha / 4).round();
      }
    }
    (into.getContext('2d')! as web.CanvasRenderingContext2D).putImageData(
      web.ImageData(small.toJS, side),
      0,
      0,
    );
  }

  static final Map<ItemLight, Lamps> _iconLamps = <ItemLight, Lamps>{
    ItemLight.flat: const Lamps(
      Vector3(-0.2225, 0.1715, 0.9597),
      Vector3(-0.215, 0.9718, 0.0966),
    ),
    ItemLight.solid: const Lamps(
      Vector3(-0.9334, 0.2627, -0.2443),
      Vector3(-0.1036, 0.9766, 0.1884),
    ),
    ItemLight.figure: Lamps(
      const Vector3(0.2, 1, 1).normalized,
      const Vector3(-0.2, 1, 0).normalized,
    ),
  };

  void _draw(Shot shot, {bool glows = false, Lamps? lamps, bool hard = false}) {
    final StageFrame frame = shot.frame;
    final SkyPicture? sky = shot.sky;
    final MeshPass meshes = _passes.meshes;
    final bool open = sky == null;
    _gl
      ..enable(Gl.DEPTH_TEST)
      ..depthFunc(Gl.LEQUAL)
      ..depthMask(true)
      ..disable(Gl.BLEND)
      ..frontFace(Gl.CW)
      ..disable(Gl.CULL_FACE)
      ..clearColor(0, 0, 0, open ? 0 : 1)
      ..clear(Gl.COLOR_BUFFER_BIT | Gl.DEPTH_BUFFER_BIT)
      ..colorMask(true, true, true, open);
    if (!hard) _gl.enable(Gl.SAMPLE_ALPHA_TO_COVERAGE);
    meshes.startCut(shot, lamps, clear: open, hard: hard);
    final Ground? ground = frame.stage.ground;
    if (ground != null) {
      _gl.enable(Gl.CULL_FACE);
      _drawGround(shot, ground, seeThrough: false);
      _gl.disable(Gl.CULL_FACE);
    }
    frame.solids.forEach(meshes.draw);
    final Iterable<ParticleBatch> hardOnes = frame.particles.where(
      (ParticleBatch batch) => !batch.blends,
    );
    if (hardOnes.isNotEmpty) {
      _passes.flat.startParticles(shot);
      for (final ParticleBatch batch in hardOnes) {
        _passes.flat.drawParticles(shot, batch);
      }
    }
    _gl.disable(Gl.SAMPLE_ALPHA_TO_COVERAGE);
    final GroundPlain? plain = ground?.plain;
    if (ground != null && plain != null) {
      _passes.sky.drawLand(shot, plain, ground, sky?.viewDistance ?? 512);
    }
    if (sky != null) _passes.sky.draw(shot, sky);
    _gl
      ..colorMask(true, true, true, true)
      ..enable(Gl.BLEND)
      ..blendFunc(Gl.ONE, Gl.ONE_MINUS_SRC_ALPHA);
    _drawMixed(shot, ground, lamps);
    _passes.flat.drawLines(
      shot,
      frame.lines.where((LineDraw line) => !line.through),
      shot.density,
      through: false,
    );
    _gl.disable(Gl.DEPTH_TEST);
    if (glows) _passes.outline.lay();
    if (frame.through.isNotEmpty) {
      meshes.startMixed(shot, lamps, clear: true);
      _gl.enable(Gl.CULL_FACE);
      frame.through.forEach(meshes.draw);
      _gl.disable(Gl.CULL_FACE);
    }
    _passes.flat.drawLines(
      shot,
      frame.lines.where((LineDraw line) => line.through),
      shot.density,
      through: true,
    );
    _gl
      ..disable(Gl.BLEND)
      ..enable(Gl.DEPTH_TEST);
  }

  void _drawMixed(Shot shot, Ground? ground, Lamps? lamps) {
    final StageFrame frame = shot.frame;
    final MeshPass meshes = _passes.meshes..startMixed(shot, lamps);
    // Behind glass there is no second wall, as in the client.
    _gl.enable(Gl.CULL_FACE);
    if (ground != null) _drawGround(shot, ground, seeThrough: true);
    final Mesh? shadows = frame.shadows;
    _gl.depthMask(false);
    if (shadows != null) meshes.drawLand(shadows, 'shadow');
    _gl.depthMask(true);
    bool onMeshes = true;
    int next = 0;
    void meshesUntil(double distance) {
      for (; next < frame.mixed.length; next++) {
        final MeshDraw draw = frame.mixed[next];
        if (draw.distance <= distance) return;
        if (!onMeshes) meshes.startMixed(shot, lamps);
        onMeshes = true;
        if (draw.thin) _gl.depthMask(false);
        meshes.draw(draw);
        if (draw.thin) _gl.depthMask(true);
      }
    }

    for (final ParticleBatch batch in frame.particles) {
      if (!batch.blends) continue;
      meshesUntil(batch.distance);
      if (onMeshes) _passes.flat.startParticles(shot);
      onMeshes = false;
      _gl.depthMask(false);
      _passes.flat.drawParticles(shot, batch);
      _gl.depthMask(true);
    }
    meshesUntil(-1);
    _gl.disable(Gl.CULL_FACE);
  }

  void _drawGround(Shot shot, Ground ground, {required bool seeThrough}) {
    final List<GroundPart> parts = shot.frame.ground;
    for (int i = 0; i < parts.length; i++) {
      // What mixes goes from far to near.
      final GroundPart part = parts[seeThrough ? parts.length - 1 - i : i];
      for (final MapEntry<int, Mesh> entry in ground.meshesOf(part).entries) {
        final GroundSheet sheet = ground.sheets[entry.key];
        if (sheet.seeThrough != seeThrough) continue;
        _passes.meshes.drawLand(entry.value, sheet.texture);
      }
    }
  }

  void _lamps(LightTable lights) {
    _gl.activeTexture(Gl.TEXTURE1);
    _passes.lamps ??= _gl.createTexture();
    _gl.bindTexture(Gl.TEXTURE_2D, _passes.lamps);
    if (identical(lights, _passes.lampsOf)) return;
    final Uint8List pixels = lights.pixels;
    if (_passes.lampsOf == null) {
      _gl
        ..texStorage2D(Gl.TEXTURE_2D, 1, Gl.RGBA8, 16, 16)
        ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_MIN_FILTER, Gl.LINEAR)
        ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_WRAP_S, Gl.CLAMP_TO_EDGE)
        ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_WRAP_T, Gl.CLAMP_TO_EDGE);
    }
    _passes.lampsOf = lights;
    _gl.texSubImage2D(
      Gl.TEXTURE_2D,
      0,
      0,
      0,
      16.toJS,
      16.toJS,
      Gl.RGBA.toJS,
      Gl.UNSIGNED_BYTE,
      pixels.toJS,
    );
  }

  void dispose() {
    canvas
      ..removeEventListener('webglcontextlost', _onLost)
      ..removeEventListener('webglcontextrestored', _onBack);
    _lost = true;
    textures.dispose();
    _passes.dispose();
    (_gl.getExtension('WEBGL_lose_context') as web.WEBGL_lose_context?)
        ?.loseContext();
  }
}

/// Everything that dies with a lost context.
final class _Passes {
  _Passes(Gl gl)
    : buffers = CardMeshes(gl),
      sky = SkyPass(gl),
      flat = FlatPass(gl),
      outline = OutlinePass(gl),
      target = SampledTarget(gl),
      aside = SampledTarget(gl),
      asideFlat = FlatTarget(gl) {
    meshes = MeshPass(gl, buffers);
    <Program>[...meshes.first, ...sky.first].forEach(_start);
  }

  static void _start(Program program) => program.start();

  bool get ready =>
      painted ||
      <Program>[
        ...meshes.first,
        ...sky.first,
      ].every((Program program) => program.ready);

  /// Has the rest ready before something needs it.
  void startLater() => <Program>[
    ...sky.later,
    ...flat.later,
    ...meshes.later,
    ...outline.later,
  ].forEach(_start);

  final CardMeshes buffers;
  final SkyPass sky;
  final FlatPass flat;
  final OutlinePass outline;
  final SampledTarget target;
  final SampledTarget aside;
  final FlatTarget asideFlat;
  late final MeshPass meshes;
  web.WebGLTexture? lamps;
  LightTable? lampsOf;
  bool painted = false;

  void dispose() {
    buffers.dispose();
    outline.dispose();
    target.dispose();
    aside.dispose();
    asideFlat.dispose();
  }
}
