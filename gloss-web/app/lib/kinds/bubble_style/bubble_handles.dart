import 'package:block_stage/block_stage.dart';

import '../../logic/bubble_preview.dart';
import '../../model/gloss_bubble_style.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import 'bubble_things.dart';

/// Where the bubbles begin and how far apart they are, while the pointer is on
/// one of them.
WorldHandles bubbleHandles(
  GlossBubbleStyleDoc style,
  StageSituation now,
  GlossBubblePreviewTimeline talk, {
  required Vector3 eyes,
}) {
  final WorldHandles handles = WorldHandles(now, 'bubble');
  final bool isTouched = handles.touches('bubble');
  final Vector3 from = eyes + bubbleOffset(style);
  if (isTouched || handles.isOpen('text')) {
    handles.dot(
      'offset',
      from,
      crossed: true,
      onMove: (Vector3 to, bool shift) =>
          handles.put3(const JsonPath('offset'), to - eyes, shift: shift),
    );
  }
  final List<GlossBubblePreviewBubble> shown = talk.bubblesAt(
    (now.tick * 50).round(),
  );
  if (shown.length > 1 && (isTouched || handles.isOpen('stack'))) {
    final double apart = style.stackDistance.clamp(.05, 2).toDouble();
    handles.along(
      'stack',
      path: const JsonPath('stackDistance'),
      from: from,
      way: Vector3.up * (shown[shown.length - 2].stackY / apart),
      value: apart,
      min: .05,
      max: 2,
      step: .01,
      cursor: StageCursor.resizeVertical,
    );
  }
  return handles;
}
