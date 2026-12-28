/// What a client shows of one dropped stack, from the throw until it has
/// rested a while.
///
/// The server looks at an item every few ticks and sends a new pose, and the
/// client moves to it. So a moment lies between two polls of a [DropLife].
library;

import 'dart:math' as math;

import '../config/showcase_flavor.dart';
import '../model/gloss_names.dart';
import '../model/gloss_real_drop_animation.dart';
import '../model/gloss_real_drops.dart';
import 'drops/drop_engine.dart';
import 'drops/drop_life.dart';
import 'drops/drop_limits.dart';
import 'drops/drop_seed.dart';
import 'mc_text.dart';
import 'real_drop_animation.dart';
import 'real_drop_block_geometry.dart';
import 'real_drop_context.dart';
import 'real_drop_labels.dart';
import 'real_drop_model.dart';
import 'real_drop_script.dart';

/// The stacks a stage shows in turn while nobody has picked one: one of every
/// family in [DropModelKind].
const List<String> dropStageRotation = <String>[
  'cobblestone',
  'diamond_pickaxe',
  'oak_slab',
];

/// How far from the feet of the player a stack comes to rest, with no physics
/// of its own.
const double dropStageThrowBlocks = 3.3;

/// The surface of water that is one block deep.
const double dropStageWaterLevel = 8 / 9;

final class DropStageEnvironment {
  const DropStageEnvironment({this.water = false, this.ledge = 0});

  final bool water;

  /// Blocks from the floor up to the feet of the one who throws.
  final double ledge;

  /// The stage is open ground at noon.
  static const int light = 15;
}

/// One item or block display.
final class DropStageVisual {
  const DropStageVisual({
    required this.index,
    required this.x,
    required this.y,
    required this.z,
    required this.rotation,
    required this.scale,
    required this.scaleX,
    required this.scaleY,
    required this.scaleZ,
    required this.glowArgb,
    required this.visible,
  });

  /// Its place in the stack.
  final int index;

  /// Of the middle of the model, in blocks from the item.
  final double x;
  final double y;
  final double z;
  final DropRotation rotation;

  /// The edge of the model in blocks, which the scales of clips and script
  /// multiply.
  final double scale;
  final double scaleX;
  final double scaleY;
  final double scaleZ;

  /// 0 means no outline.
  final int glowArgb;
  final bool visible;

  /// The place, turn and size move, the rest changes at once.
  DropStageVisual towards(DropStageVisual to, double progress) =>
      DropStageVisual(
        index: index,
        x: _mix(x, to.x, progress),
        y: _mix(y, to.y, progress),
        z: _mix(z, to.z, progress),
        rotation: rotation.slerp(to.rotation, progress),
        scale: to.scale,
        scaleX: _mix(scaleX, to.scaleX, progress),
        scaleY: _mix(scaleY, to.scaleY, progress),
        scaleZ: _mix(scaleZ, to.scaleZ, progress),
        glowArgb: to.glowArgb,
        visible: to.visible,
      );
}

/// The stack at one moment, as a client shows it.
final class DropStageFrame {
  const DropStageFrame({
    required this.visuals,
    required this.carrierY,
    required this.carrierZ,
    required this.poll,
    required this.label,
    required this.labelY,
    required this.modelKind,
    required this.modelScale,
    required this.scriptFailures,
  });

  final List<DropStageVisual> visuals;

  /// Of the item, in blocks over the ground and away from the player.
  final double carrierY;
  final double carrierZ;

  /// The last look of the server at the item.
  final DropPoll poll;

  final String label;

  /// Over the item, in blocks.
  final double labelY;
  final DropModelKind modelKind;
  final double modelScale;

  /// Parts of the script that failed, in the spelling of the server.
  final Set<String> scriptFailures;

  DropAnimationPhase get phase => poll.phase;
  bool get settled => poll.settled;
  bool get grounded => poll.onGround;
  bool get submerged => poll.inWater;
  int get bounces => poll.bounces;
  int get interpolationTicks => poll.interpolation;

  /// The light the clips give the models, 0 for the light of the place.
  int get lightLevel => poll.clips.lightLevel;

  DropStageFrame copyWith({List<DropStageVisual>? visuals}) => DropStageFrame(
    visuals: visuals ?? this.visuals,
    carrierY: carrierY,
    carrierZ: carrierZ,
    poll: poll,
    label: label,
    labelY: labelY,
    modelKind: modelKind,
    modelScale: modelScale,
    scriptFailures: scriptFailures,
  );
}

final class DropStageTimeline {
  DropStageTimeline(
    this.doc,
    this.drop, {
    this.environment = const DropStageEnvironment(),
    this.names = const GlossNamesCatalog(),
    this.roll = 0,
    double height = dropThrowHeight,
    double pitch = 0,
    int rest = 50,
  }) : modelKind = realDropModelKind(drop.registryName, block: drop.block),
       _look = realDropAsRead(doc.presentation) {
    final GlossRealDropScript? script = _look.script;
    if (script != null && script.enabled) {
      _script = RealDropScriptPlan.compile(script);
    }
    final int count = realDropVisualCount(
      drop.amount,
      drop.maxStackSize,
      _look.limits.maxVisualsPerStack,
    );
    final DropLife life = DropLife(
      look: _look,
      kind: modelKind,
      seed: _seed,
      material: drop.registryName,
      clips: RealDropAnimationPlan(_look.animation),
      scriptMoves: scriptActive && _script.continuous,
      waterLevel: environment.water ? dropStageWaterLevel : 0,
      height: height + environment.ledge,
      hand: roll == 0 ? null : _seed.hand,
      pitch: pitch,
      rest: rest,
    );
    cycleMs = life.ticks * 50;
    restsAt = life.restsAt ?? life.ticks - 1;
    begins = life.begins;
    for (final DropPoll poll in life.polls) {
      final _Sent? before = _sent.isEmpty ? null : _sent.last;
      if (!poll.poses && before != null) {
        _sent.add(before.stays(poll));
        continue;
      }
      final Set<String> failures = <String>{};
      final List<DropStageVisual> to = <DropStageVisual>[
        for (int index = 0; index < count; index++)
          _visual(index, count, poll, failures),
      ];
      final double tick = poll.tick.toDouble();
      _sent.add(
        _Sent(
          poll: poll,
          posed: poll.tick,
          duration: before == null ? 0 : poll.interpolation,
          from: before?.visualsAt(tick) ?? to,
          to: to,
          y: before?.yAt(tick) ?? poll.y,
          z: before?.zAt(tick) ?? poll.z,
          failures: failures,
        ),
      );
    }
  }

  final GlossRealDropSettingsDoc doc;
  final ShowcaseDrop drop;
  final DropModelKind modelKind;
  final DropStageEnvironment environment;
  final GlossNamesCatalog names;

  /// Chance decides another way for each number. 0 throws straight.
  final int roll;
  final GlossRealDropPresentation _look;

  late final DropSeed _seed = DropSeed.named(
    roll == 0 ? drop.registryName : '${drop.registryName} $roll',
  );
  RealDropScriptPlan _script = RealDropScriptPlan.empty;
  final List<_Sent> _sent = <_Sent>[];

  /// The edge of a model, in blocks.
  double get modelScale => realDropScale(modelKind, _look.scale);

  /// From one throw to the next.
  late final int cycleMs;

  /// The tick at which it came to rest.
  late final int restsAt;

  /// The tick at which each trigger first started its clips.
  late final Map<GlossRealDropAnimationTrigger, int> begins;

  bool get scriptActive =>
      _script.isValid && _script != RealDropScriptPlan.empty;

  double get random => _seed.random;

  /// `{type}` of the label.
  late final String typeName = glossDropTypeName(
    _look.labels,
    drop.registryName,
    displayName: drop.displayName,
    names: names,
  );

  late final String plainTypeName = parseMcText(typeName).plainText;

  late final String label = glossDropLabel(
    _look.labels,
    material: drop.registryName,
    count: drop.amount,
    displayName: drop.displayName,
    contents: drop.contents,
    names: names,
  );

  /// At [ms] since the first throw. It is thrown again after each [cycleMs].
  DropStageFrame frameAt(int ms) => _frameAt((ms % cycleMs) / 50);

  /// At [tick] since the only throw. What moves while it lies goes on.
  DropStageFrame lyingAt(double tick) {
    final double end = cycleMs / 50 - 1;
    return _frameAt(
      tick <= end || restsAt >= end
          ? math.min(tick, end)
          : restsAt + (tick - restsAt) % (end - restsAt),
    );
  }

  DropStageFrame _frameAt(double tick) {
    int at = _sent.length - 1;
    while (at > 0 && _sent[at].poll.tick > tick) {
      at--;
    }
    final _Sent sent = _sent[at];
    return DropStageFrame(
      visuals: sent.visualsAt(tick),
      carrierY: sent.yAt(tick),
      carrierZ: sent.zAt(tick),
      poll: sent.poll,
      label: label,
      labelY: _look.labels.yOffset.clamp(-4, 16),
      modelKind: modelKind,
      modelScale: modelScale,
      scriptFailures: sent.failures,
    );
  }

  /// `RealDropService.visualTransformation`
  DropStageVisual _visual(
    int index,
    int count,
    DropPoll poll,
    Set<String> failures,
  ) {
    final RealDropAnimationSample clips = poll.clips;
    final RealDropScriptSample script = scriptActive
        ? _script.sample(_context(index, count, poll))
        : RealDropScriptSample.neutral;
    failures.addAll(script.failed);
    final DropRotation rotation = realDropIndexedRotation(poll.rotation, index)
        .rotateX((clips.rotationX + script.rotationX) * _radians)
        .rotateY((clips.rotationY + script.rotationY) * _radians)
        .rotateZ((clips.rotationZ + script.rotationZ) * _radians);
    final double scaleX = clips.scaleX * script.scaleX;
    final double scaleY = clips.scaleY * script.scaleY;
    final double scaleZ = clips.scaleZ * script.scaleZ;
    final ({double x, double y, double z}) offset = realDropOffset(
      index,
      _look.limits.spread,
    );
    final List<double> middle = <double>[
      offset.x + clips.offsetX + script.offsetX,
      offset.y + clips.offsetY + script.offsetY,
      offset.z + clips.offsetZ + script.offsetZ,
    ];
    if (modelKind == DropModelKind.flat) {
      middle[1] += realDropAuthoredYOffset(drop.registryName);
    } else {
      final RealDropBlockGeometry block = realDropBlockGeometry(
        drop.registryName,
      );
      if (poll.onGround) {
        middle[1] += rotation.verticalHalfExtentCuboid(
          block.width * modelScale * scaleX,
          block.height * modelScale * scaleY,
          block.depth * modelScale * scaleZ,
        );
      }
      // The plugin puts the middle of the block's shape there, which for a
      // slab lies below the middle of the model.
      final double up = (1 - block.height) / 2 * modelScale * scaleY;
      for (int axis = 0; axis < 3; axis++) {
        middle[axis] += rotation.m[axis * 3 + 1] * up;
      }
    }
    return DropStageVisual(
      index: index,
      x: middle[0],
      y: middle[1],
      z: middle[2],
      rotation: rotation,
      scale: modelScale,
      scaleX: scaleX,
      scaleY: scaleY,
      scaleZ: scaleZ,
      glowArgb: script.glowArgb == 0 ? clips.glowArgb : script.glowArgb,
      visible: script.visible && clips.visible,
    );
  }

  RealDropScriptContext _context(int index, int count, DropPoll poll) =>
      RealDropScriptContext(
        t: poll.tick / 20,
        age: poll.tick,
        index: index,
        count: count,
        amount: drop.amount,
        onGround: poll.supported,
        settled: poll.settled,
        phase: poll.phase.name.toUpperCase(),
        stateTime: poll.phaseTicks / 20,
        impactSpeed: poll.impactSpeed,
        inWater: poll.inWater,
        inLava: false,
        bounces: poll.bounces,
        velocityX: poll.velocityX,
        velocityY: poll.velocityY,
        velocityZ: poll.velocityZ,
        height: poll.y,
        blockLight: DropStageEnvironment.light,
        skyLight: DropStageEnvironment.light,
        random: random,
        material: drop.registryName,
        kind: modelKind,
      );

  static const double _radians = math.pi / 180;
}

/// What the client got with one poll, and what it showed until then.
final class _Sent {
  const _Sent({
    required this.poll,
    required this.posed,
    required this.duration,
    required this.from,
    required this.to,
    required this.y,
    required this.z,
    required this.failures,
  });

  final DropPoll poll;

  /// When the pose came, and how many ticks the client takes to reach it.
  final int posed;
  final int duration;
  final List<DropStageVisual> from;
  final List<DropStageVisual> to;

  /// Where the item was seen when the poll came.
  final double y, z;
  final Set<String> failures;

  _Sent stays(DropPoll next) {
    final double tick = next.tick.toDouble();
    return _Sent(
      poll: next,
      posed: posed,
      duration: duration,
      from: from,
      to: to,
      y: yAt(tick),
      z: zAt(tick),
      failures: failures,
    );
  }

  List<DropStageVisual> visualsAt(double tick) {
    // The plugin starts a move one tick back, so its first tick is never seen.
    final double progress = duration <= 0
        ? 1
        : math.min(1, (tick - posed + 1) / duration);
    if (progress >= 1) return to;
    return <DropStageVisual>[
      for (int index = 0; index < to.length; index++)
        from[index].towards(to[index], progress),
    ];
  }

  double yAt(double tick) => _mix(y, poll.y, _carried(tick));
  double zAt(double tick) => _mix(z, poll.z, _carried(tick));

  double _carried(double tick) {
    final int ticks = math.min(poll.interpolation, 59);
    return ticks <= 0 ? 1 : math.min(1, (tick - poll.tick) / ticks);
  }
}

double _mix(double from, double to, double progress) =>
    from + (to - from) * progress;
