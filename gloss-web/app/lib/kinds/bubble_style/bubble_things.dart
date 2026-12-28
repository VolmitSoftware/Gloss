import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/bubble_motion.dart';
import '../../logic/bubble_preview.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_bubble_style.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_particles.dart';
import '../../stage/world_steps.dart';
import '../../stage/world_text.dart';
import '../../state/editor_store.dart';

/// The bubbles of [talk] over a player, at [tick] of the talk. [eyes] says
/// where his eyes are: a bubble that does not follow him stays where they were
/// when he spoke.
List<StageThing> bubbleThings(
  GlossBubbleStyleDoc style,
  StageSituation now,
  GlossBubblePreviewTimeline talk, {
  required double tick,
  required Vector3 Function(double tick) eyes,
  String key = 'bubble',
  bool pressable = false,
}) {
  if (tick < 0 || now.tier == DistanceTier.culled) return const <StageThing>[];
  final int pace = math.max(1, style.refresh.motionTicks ?? temporaryTicks);
  final Vector3 offset = bubbleOffset(style);
  return <StageThing>[
    for (final GlossBubblePreviewBubble bubble in talk.bubblesAt(
      (toldAt(tick, every: pace) * 50).round(),
    ))
      ..._things(
        '$key-${bubble.number}',
        style,
        now,
        bubble,
        stepped<_Moment>(
          tick,
          (double told) => _momentAt(
            talk,
            bubble,
            told,
            eyes(style.followPlayer ? told : bubble.at / 50) + offset,
          ),
          _mixed,
          every: pace,
        ),
        pressable: pressable,
      ),
  ];
}

/// From the eyes to the newest bubble.
Vector3 bubbleOffset(GlossBubbleStyleDoc style) =>
    Vector3(style.offset[0], style.offset[1], style.offset[2]);

/// What of a bubble glides.
typedef _Moment = ({Vector3 place, Vector3 scale, Vector3 turn});

_Moment _momentAt(
  GlossBubblePreviewTimeline talk,
  GlossBubblePreviewBubble bubble,
  double told,
  Vector3 from,
) {
  final GlossBubblePreviewBubble then = talk
      .bubblesAt((told * 50).round())
      .firstWhere(
        (GlossBubblePreviewBubble one) => one.number == bubble.number,
        // It came just now.
        orElse: () => bubble,
      );
  final GlossBubbleMotionFrame motion = then.motion;
  return (
    place:
        from +
        Vector3(
          motion.translationX,
          then.stackY + motion.translationY,
          motion.translationZ,
        ),
    scale: Vector3(motion.scaleX, motion.scaleY, motion.scaleZ),
    turn: Vector3(motion.rotationX, motion.rotationY, motion.rotationZ),
  );
}

_Moment _mixed(_Moment from, _Moment to, double part) => (
  place: from.place + (to.place - from.place) * part,
  scale: from.scale + (to.scale - from.scale) * part,
  turn: from.turn + (to.turn - from.turn) * part,
);

List<StageThing> _things(
  String key,
  GlossBubbleStyleDoc style,
  StageSituation now,
  GlossBubblePreviewBubble bubble,
  _Moment at, {
  required bool pressable,
}) {
  final DisplayPose pose = DisplayPose(
    scaleX: at.scale.x,
    scaleY: at.scale.y,
    scaleZ: at.scale.z,
    turnX: at.turn.x,
    turnY: at.turn.y,
    turnZ: at.turn.z,
    opacity: bubble.motion.opacity.toDouble(),
  );
  final Vector3 place = at.place;
  final List<GlossLineRender> lines = bubbleLines(style, now, bubble);
  return <StageThing>[
    ...textDisplay(
      key,
      place: place,
      rows: rowsOf(lines),
      style: style.style,
      box: now.tier == DistanceTier.full ? style.box : null,
      pose: pose,
      pressable: pressable,
    ),
    ...particlesOf(
      key,
      now: now,
      layers: style.particleLayers,
      frame: displayFrame(
        place,
        billboard: billboardOf(style.style.billboard),
        eye: now.eye,
        turn: pose.turn,
      ),
      targets: ParticleText(
        particleTextOf(lines),
        style.style,
        scale: at.scale.y,
      ).targets,
    ),
  ];
}

/// The wrapped lines of a bubble as they stand at this moment.
List<GlossLineRender> bubbleLines(
  GlossBubbleStyleDoc style,
  StageSituation now,
  GlossBubblePreviewBubble bubble,
) {
  final EditorStore store = now.part.workspace.store;
  final int pace = style.refresh.contentTicks ?? temporaryTicks;
  return glossDisplayLines(
    renderGlossBubblePreviewText(
      style,
      bubble,
      animations: store.workspaceAnimations,
      emoji: store.workspaceEmoji,
      nowMs: now.ms - now.ms % (math.max(1, pace) * 50),
    ),
  );
}

/// How wide the widest bubble of the talk is, and how high the highest stack
/// comes over the eyes. Flying away does not count.
({double width, double height}) bubbleRoom(
  GlossBubbleStyleDoc style,
  StageSituation now,
  GlossBubblePreviewTimeline talk,
) {
  double wide = 0, high = 0;
  final Map<int, ({double width, double height})> sizes =
      <int, ({double width, double height})>{};
  for (int ms = 0; ms < talk.endMs; ms += 250) {
    for (final GlossBubblePreviewBubble bubble in talk.bubblesAt(ms)) {
      final ({double width, double height}) size = sizes.putIfAbsent(
        bubble.number,
        () => sizeOfRows(
          rowsOf(bubbleLines(style, now, bubble)),
          now.models.font,
          style.style,
        ),
      );
      wide = math.max(wide, size.width);
      high = math.max(high, style.offset[1] + bubble.stackY + size.height);
    }
  }
  return (width: wide, height: high);
}
