import 'package:block_stage/block_stage.dart';

import '../../logic/real_drop_model.dart';
import '../../logic/real_drop_stage.dart';
import '../../model/gloss_real_drops.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import 'drop_things.dart';

/// The numbers of a drop that are dragged on it, while the look [id] shows. The
/// other arguments are the ones of [dropThings].
WorldHandles dropHandles(
  GlossRealDropPresentation look,
  StageSituation now,
  DropStageFrame frame, {
  required Vector3 feet,
  String? id,
  double yaw = -90,
}) {
  final WorldHandles handles = WorldHandles.ofLook(now, 'drop', id);
  // While it flies nobody can take hold of it.
  if (now.tier == DistanceTier.culled || now.plays) return handles;
  final Matrix4 thrown = Matrix4.placed(feet, yaw: yaw);
  final Vector3 item = thrown.apply(Vector3(0, frame.carrierY, frame.carrierZ));
  Vector3 placeOf(DropStageVisual visual) => thrown.apply(
    Vector3(visual.x, frame.carrierY + visual.y, frame.carrierZ + visual.z),
  );
  final bool onModel = handles.touches('drop-') && now.over != 'drop-label';
  if (look.labels.enabled &&
      (handles.isOpen('labels') ||
          now.over == 'drop-label' ||
          handles.touches('drop/label'))) {
    final Vector3 at = item + Vector3(0, frame.labelY, 0);
    handles.along(
      'label',
      path: const JsonPath('labels.yOffset'),
      from: item,
      way: Vector3.up,
      value: frame.labelY,
      min: -4,
      max: 16,
      cursor: StageCursor.resizeVertical,
      places: <Vector3>[
        at - now.eye.right * .2,
        at + now.eye.right * .2,
        item,
        at,
      ],
    );
  }
  if (frame.visuals.isEmpty) return handles;
  final DropStageVisual first = frame.visuals.first;
  if (handles.isOpen('size') || onModel || handles.touches('drop/size')) {
    final (String path, double scale) = switch (frame.modelKind) {
      DropModelKind.flat => ('scale.flatItems', look.scale.flatItems),
      DropModelKind.thin => ('scale.thinBlocks', look.scale.thinBlocks),
      _ => ('scale.defaultScale', look.scale.defaultScale),
    };
    handles.corner(
      'size',
      path: JsonPath(path),
      middle: placeOf(first),
      reach: .5,
      value: scale,
      min: .05,
      max: 2,
    );
  }
  if (frame.visuals.length > 1 &&
      look.limits.spread > 0 &&
      (handles.isOpen('density') || handles.touches('drop/spread'))) {
    final Vector3 way =
        (placeOf(frame.visuals[1]) - item) * (1 / look.limits.spread);
    if (way.length > 1e-6) {
      handles.along(
        'spread',
        path: const JsonPath('limits.spread'),
        from: item,
        way: way,
        value: look.limits.spread,
        min: 0,
        max: 1,
      );
    }
  }
  return handles;
}
