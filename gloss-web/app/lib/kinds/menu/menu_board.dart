import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/viewport_math.dart';
import '../../preview/menu_place.dart';
import '../../property/property_context.dart';
import '../../stage/playback.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_controller.dart';
import '../../stage/world_creature.dart';
import '../../state/editor_store.dart';
import 'canvas_camera.dart';
import 'canvas_run.dart';
import 'menu_particles.dart';
import 'menu_things.dart';

/// The menu behind the canvas: the things of Play without perspective, as they
/// hang before a player who stands at 0 and looks north.
///
/// One block of the world is one block of the canvas. The canvas over it draws
/// the lines, the names and what the hand does.
final class MenuBoard {
  MenuBoard(PropertyContext part, this._run, this._camera)
    : _part = part,
      _memory = StageMemory() {
    world.orbit
      ..flat = true
      ..floor = null;
    world
      ..time = (() => _clock.tick)
      ..addListener(_dressed);
    _run.addListener(show);
    _camera.addListener(look);
  }

  final PropertyContext _part;
  final CanvasRun _run;
  final CanvasCamera _camera;
  final StageMemory _memory;

  final WorldController world = WorldController(freeCamera: false);

  Playback get _clock => _part.session.playback;

  /// The figure stands this far to the left of the menu, and only for its size.
  static const double _beside = .8, _faint = .25;

  static const Vector3 _feet = Vector3.zero;

  // --- the view -------------------------------------------------------------------

  /// Puts the eye where the canvas looks.
  void look() {
    final HuiViewport view = _camera.viewport;
    if (view.widthPx <= 0 || view.heightPx <= 0) return;
    final OrbitRig orbit = world.orbit;
    final double tall = view.heightPx / view.pixelsPerBlock;
    orbit
      ..flyTo(
        target: Vector3(
          view.screenToWorldX(view.widthPx / 2),
          view.screenToWorldY(view.heightPx / 2),
          0,
        ),
        yaw: 180,
        pitch: 0,
        distance: tall / 2 / math.tan(orbit.fieldOfView / 2 * degree),
      )
      ..arrive();
    world.notify();
  }

  // --- what stands there --------------------------------------------------------------

  Object? _models;

  void _dressed() {
    if (identical(world.models, _models)) return;
    _models = world.models;
    _memory.clear();
    show();
  }

  /// Draws the scene of the canvas again.
  void show() {
    final HuiBackdropMode backdrop = _run.store.backdrop;
    final StageSky? sky = backdrop == HuiBackdropMode.sky
        ? StageSky(dayTime: _part.session.sample.time.toDouble(), clouds: false)
        : null;
    world.stage
      ..sky = sky
      ..ground = sky == null ? null : _groundOf(world);
    world
      ..show(_things())
      ..moves = _run.moves
      ..notify();
  }

  List<StageThing> _things() {
    final StageSituation now = StageSituation(
      _part,
      ms: _run.ms,
      tick: _clock.tick,
      eye: world.rig.eye,
      models: world.models,
      memory: _memory,
      plays: _clock.playing,
    );
    final MenuPlace place = MenuPlace.of(
      _run.store.menu.offset,
      _feet,
      scale: _run.scene.uiScale,
    );
    final List<MenuPart> parts = menuParts(_run.scene, place);
    final double left = _run.scene.iconBounds?.minX ?? _run.store.menu.offset.x;
    return <StageThing>[
      _ghost(now, Vector3(left - _beside, 0, 0)),
      for (final MenuPart part in parts)
        ...partThings(
          'menu/${part.id}',
          part,
          now,
          images: _part.workspace.images,
          pressable: false,
        ),
      ...menuParticles(
        'menu/particles',
        parts,
        _run.scene.particleLayers,
        place: place,
        now: now,
      ),
    ];
  }

  static Figure _ghost(StageSituation now, Vector3 feet) {
    final Figure figure = creatureFigure(
      'player',
      'player',
      now,
      feet: feet,
      yaw: 180,
      pressable: false,
    );
    return Figure(
      figure.key,
      place: figure.place,
      parts: figure.parts,
      opacity: _faint,
      pressable: false,
    );
  }

  static Ground? _groundOf(WorldController world) {
    final GroundPlain? plain = world.models.meadow?.plain;
    if (plain == null) return null;
    return _grounds[plain] ??= Ground(
      blocks: const _Air(),
      box: const BlockBox(0, 0, 0, 0, 0, 0),
      plain: plain,
    );
  }

  static final Expando<Ground> _grounds = Expando<Ground>();

  void dispose() {
    _run.removeListener(show);
    _camera.removeListener(look);
    world
      ..removeListener(_dressed)
      ..dispose();
  }
}

/// The land goes on to the horizon without a single block.
final class _Air implements BlockVolume {
  const _Air();

  @override
  StageBlock? blockAt(int x, int y, int z) => null;
}
