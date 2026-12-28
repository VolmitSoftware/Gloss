import 'dart:math' as math;

import '../../model/gloss_real_drop_animation.dart';
import '../../model/gloss_real_drops.dart';
import '../real_drop_animation.dart';
import '../real_drop_model.dart';
import 'drop_engine.dart';
import 'drop_seed.dart';
import 'item_flight.dart';

/// The item and its presentation at one poll of the server.
final class DropPoll {
  DropPoll._(
    this.tick,
    ItemFlight item,
    DropEngine engine,
    this.clips, {
    required this.supported,
    required this.bounces,
    required this.poses,
    required this.interpolation,
  }) : y = item.y,
       z = item.z,
       velocityX = item.vx,
       velocityY = item.vy,
       velocityZ = item.vz,
       onGround = item.onGround,
       inWater = item.inWater,
       rotation = engine.rotation,
       phase = engine.phase,
       phaseTicks = engine.phaseTicks,
       impactSpeed = engine.impactSpeed;

  /// Since the throw.
  final int tick;

  final double y, z;
  final double velocityX, velocityY, velocityZ;
  final bool onGround;
  final bool inWater;

  /// On the ground, and not on its way up from it.
  final bool supported;
  final int bounces;

  final DropRotation rotation;
  final DropAnimationPhase phase;
  final int phaseTicks;
  final double impactSpeed;
  final RealDropAnimationSample clips;

  /// Whether the server sends a new pose with this poll.
  final bool poses;

  /// Ticks over which the client moves to what this poll sends.
  final int interpolation;

  bool get settled => phase == DropAnimationPhase.settled;
}

/// One item from the throw of a player until it has rested a while. A port of
/// the tick of `RealDropService`, on flat ground.
final class DropLife {
  DropLife({
    required this._look,
    required this._kind,
    required this._seed,
    required this._material,
    required this._clips,
    required this._scriptMoves,
    double waterLevel = 0,
    double height = dropThrowHeight,
    ({double up, double along})? hand,
    double pitch = 0,
    this.rest = 50,
  }) : _item = ItemFlight(
         x: 0,
         y: height,
         z: 0,
         vx: 0,
         vy: .1 - math.sin(pitch * math.pi / 180) * .3 + (hand?.up ?? 0) * .1,
         vz: math.cos(pitch * math.pi / 180) * .3 + (hand?.along ?? 0) * .02,
         waterLevel: waterLevel,
       ) {
    _engine = DropEngine(
      _look,
      _kind,
      spin: _spin(0),
      landing: realDropLandingRotation(
        _kind,
        _look.landing,
        _seed.landing,
        face: _seed.face,
      ),
    );
    _run();
  }

  final GlossRealDropPresentation _look;
  final DropModelKind _kind;
  final DropSeed _seed;
  final String _material;
  final RealDropAnimationPlan _clips;
  final bool _scriptMoves;

  final ItemFlight _item;
  late final DropEngine _engine;

  /// How many ticks it lies at the least.
  final int rest;

  /// When it came to rest, or null for one that never does.
  int? restsAt;

  /// The first one is the throw itself.
  final List<DropPoll> polls = <DropPoll>[];

  /// When the next throw begins.
  late final int ticks;

  /// The tick at which each trigger first started its clips.
  final Map<GlossRealDropAnimationTrigger, int> begins =
      <GlossRealDropAnimationTrigger, int>{};

  final Map<GlossRealDropAnimationTrigger, int> _events =
      <GlossRealDropAnimationTrigger, int>{};
  RealDropAnimationSample _sample = RealDropAnimationSample.neutral;
  ({double x, double y, double z})? _held;
  bool _wasOnGround = false;
  bool _wasInWater = false;
  late double _lastVelocityY = _item.vy;
  double _lastX = 0, _lastZ = 0;
  int _bounces = 0;

  void _run() {
    _sample = _clips.sample(_material, _active(0));
    _holdOrRelease();
    int end = _longestFlight + _look.landing.settleDelayTicks;
    _keep(0, supported: false, poses: true);
    int last = 0;
    int next = math.max(1, _look.limits.updateIntervalTicks);
    bool settled = false;
    for (int tick = 1; tick <= end; tick++) {
      _item.tick();
      if (tick < next) continue;
      next = tick + math.max(1, _poll(tick, tick - last));
      last = tick;
      if (!settled && _engine.settled) {
        settled = true;
        restsAt = tick;
        end = tick + _rest;
      }
    }
    ticks = end;
  }

  /// Returns the ticks until the next poll.
  int _poll(int tick, int elapsed) {
    _holdOrRelease();
    final bool onGround = _item.onGround;
    final bool inWater = _item.inWater;
    final GlossRealDropPhysics? physics = _look.physics;
    bool bounced = false;
    if (_sample.physics) {
      _item.gravity = true;
      if (physics != null && physics.enabled) {
        _item.gravity = !dropFloats(physics);
        bounced = dropPhysicsStep(
          physics,
          _item,
          wasOnGround: _wasOnGround,
          lastVelocityY: _lastVelocityY,
          inWater: inWater,
          ticks: elapsed,
        );
      }
    }
    bounced |= dropRebounded(
      onGround: onGround,
      lastVelocityY: _lastVelocityY,
      velocityY: _item.vy,
    );
    if (bounced) {
      _bounces++;
      if (_look.motion.changeOnBounce) _engine.spin = _spin(_bounces);
    }
    final bool lands = onGround && !_wasOnGround;
    final DropPollInput input = DropPollInput.of(
      ticks: elapsed,
      onGround: onGround,
      wasSupported: _wasOnGround,
      inWater: inWater,
      bounced: bounced,
      movedX: _item.x - _lastX,
      movedZ: _item.z - _lastZ,
      velocityX: _item.vx,
      velocityY: _item.vy,
      velocityZ: _item.vz,
      lastVelocityY: _lastVelocityY,
    );
    final DropAnimationPhase before = _engine.phase;
    _engine.advance(input);
    final DropAnimationPhase now = _engine.phase;
    for (final (GlossRealDropAnimationTrigger event, bool happens)
        in <(GlossRealDropAnimationTrigger, bool)>[
          (GlossRealDropAnimationTrigger.impact, lands),
          (GlossRealDropAnimationTrigger.bounce, bounced),
          (GlossRealDropAnimationTrigger.enterFluid, inWater && !_wasInWater),
          (GlossRealDropAnimationTrigger.exitFluid, !inWater && _wasInWater),
          if (now != before) ...<(GlossRealDropAnimationTrigger, bool)>[
            (
              GlossRealDropAnimationTrigger.startRoll,
              now == DropAnimationPhase.rolling,
            ),
            (
              GlossRealDropAnimationTrigger.settle,
              now == DropAnimationPhase.settled,
            ),
            (
              GlossRealDropAnimationTrigger.wake,
              before == DropAnimationPhase.settled,
            ),
          ],
        ]) {
      if (happens) _events[event] = tick;
    }
    final List<RealDropActiveAnimationClip> active = _active(tick);
    for (final RealDropActiveAnimationClip clip in active) {
      begins.putIfAbsent(clip.trigger, () => tick - clip.elapsedTicks.round());
    }
    final RealDropAnimationSample sample = _clips.sample(_material, active);
    final bool changed = sample != _sample;
    _sample = sample;
    _keep(
      tick,
      supported: input.supported,
      poses: _engine.turned || changed || _scriptMoves,
    );
    _wasOnGround = input.supported;
    _wasInWater = inWater;
    _lastVelocityY = _item.vy;
    _lastX = _item.x;
    _lastZ = _item.z;
    final bool moves =
        _scriptMoves ||
        active.any(
          (RealDropActiveAnimationClip clip) => _clips.moves(_material, clip),
        );
    return moves ? _look.limits.updateIntervalTicks : _engine.pollDelay;
  }

  void _keep(int tick, {required bool supported, required bool poses}) =>
      polls.add(
        DropPoll._(
          tick,
          _item,
          _engine,
          _sample,
          supported: supported,
          bounces: _bounces,
          poses: poses,
          interpolation: _engine.interpolation,
        ),
      );

  /// A clip can hold the item in the air. It then goes on with the speed it
  /// had.
  void _holdOrRelease() {
    if (!_sample.physics) {
      _held ??= (x: _item.vx, y: _item.vy, z: _item.vz);
      _item
        ..gravity = false
        ..vx = 0
        ..vy = 0
        ..vz = 0;
    } else if (_held case final ({double x, double y, double z}) held) {
      _held = null;
      _item
        ..gravity = true
        ..vx = held.x
        ..vy = held.y
        ..vz = held.z;
    }
  }

  List<RealDropActiveAnimationClip> _active(int tick) =>
      <RealDropActiveAnimationClip>[
        if (_clips.enabled) ...<RealDropActiveAnimationClip>[
          RealDropActiveAnimationClip(
            GlossRealDropAnimationTrigger.spawn,
            tick.toDouble(),
          ),
          RealDropActiveAnimationClip(
            GlossRealDropAnimationTrigger.values.byName(_engine.phase.name),
            _engine.phaseTicks.toDouble(),
          ),
          for (final MapEntry<GlossRealDropAnimationTrigger, int> event
              in _events.entries)
            if (_clips.clipTicks(_material, event.key) case final double length
                when tick - event.value <= length)
              RealDropActiveAnimationClip(
                event.key,
                (tick - event.value).toDouble(),
              ),
        ],
      ];

  DropAngles _spin(int bounce) {
    final DropDraw draw = _seed.spin(bounce);
    return realDropSpin(_look.motion, draw.units, draw.negative);
  }

  /// Long enough to see what the clips do with a drop that lies still.
  int get _rest => math.min(
    math.max(200, rest),
    <double>[
      rest.toDouble(),
      _clips.clipTicks(_material, GlossRealDropAnimationTrigger.settle) ?? 0,
      _clips.clipTicks(_material, GlossRealDropAnimationTrigger.settled) ?? 0,
    ].reduce(math.max).ceil(),
  );

  /// For a drop that never comes to rest, in water or without gravity.
  static const int _longestFlight = 120;
}

/// How high over the ground a player throws an item from.
const double dropThrowHeight = 1.32;
