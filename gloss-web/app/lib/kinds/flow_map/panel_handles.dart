import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../model/runtime_panel_definition.dart';
import '../../preview/menu_place.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/world_handles.dart';
import '../menu/pulled_by.dart';

/// The numbers of a panel that are dragged in the world. [place] is where its
/// menu hangs; [moved] writes how far the whole of it goes, in blocks.
void panelHandles(
  WorldHandles handles,
  RuntimePanelDefinition board,
  MenuPlace place, {
  required void Function(Vector3 by, bool fine) moved,
}) {
  final Vector3 at = place.origin;
  final Vector3 foot = Vector3(at.x, .03, at.z);
  const double long = .3;
  handles.pulled(
    'foot',
    <Vector3>[
      foot - const Vector3(long, 0, 0),
      foot + const Vector3(long, 0, 0),
      foot - const Vector3(0, 0, long),
      foot + const Vector3(0, 0, long),
    ],
    at: (Ray3 ray) => WorldHandles.onLevel(ray, foot.y),
    moved: moved,
  );
  handles.pulled(
    'height',
    <Vector3>[foot, at - Vector3.up * .35],
    cursor: StageCursor.resizeVertical,
    at: (Ray3 ray) => PulledBy.along(ray, at, Vector3.up),
    moved: (Vector3 by, bool fine) =>
        moved(Vector3.up * math.max(-at.y, by.y), fine),
  );
  if (board.follow.mode == RuntimePanelFollowMode.none) {
    _turn(handles, foot, board.transform.yaw);
  }
  handles.corner(
    'size',
    path: const JsonPath('transform.scale'),
    middle: at,
    reach: .8,
    value: board.transform.scale,
    min: .05,
    max: 16,
  );
}

/// The way its front looks, as a hand on the ground.
void _turn(WorldHandles handles, Vector3 foot, double yaw) {
  const double long = 1;
  final Vector3 front = Matrix4.rotationY(-yaw).apply(const Vector3(0, 0, -1));
  handles.line('turn-ring', WorldHandles.ringAround(foot, long));
  handles.free(
    'turn',
    <Vector3>[foot, foot + front * long],
    onDrag: (Ray3 ray, bool shift) {
      final Vector3? to = WorldHandles.onLevel(ray, foot.y);
      if (to == null || (to - foot).length < .05) return;
      handles.put(
        const JsonPath('transform.yaw'),
        math.atan2(to.x - foot.x, foot.z - to.z) * 180 / math.pi,
        min: -180,
        max: 180,
        step: shift ? 1 : 5,
      );
    },
  );
}

/// How near a player has to be to press it, and to see it. The second ring is
/// in sight only from far away.
void panelRanges(
  WorldHandles handles,
  RuntimePanelVisibility ranges,
  Vector3 place, {
  required double eyes,
}) {
  final Vector3 foot = Vector3(place.x, 0, place.z);
  void ring(
    String name,
    String path,
    double range,
    double most,
    double height,
  ) {
    // It is measured from the feet or the eyes to the panel.
    final double down = place.y - height;
    final double radius = math.sqrt(math.max(0, range * range - down * down));
    if (radius <= 0 || radius > _widest) return;
    handles.free(
      name,
      WorldHandles.ringAround(foot, radius),
      onDrag: (Ray3 ray, bool shift) {
        final Vector3? to = WorldHandles.onLevel(ray, 0);
        if (to == null) return;
        final double far = (to - foot).length;
        handles.put(
          JsonPath(path),
          math.sqrt(far * far + down * down),
          min: .5,
          max: most,
          step: shift ? .1 : .5,
        );
      },
    );
  }

  ring(
    'press',
    'visibility.interactionRange',
    ranges.interactionRange,
    math.min(32, ranges.viewRange),
    eyes,
  );
  ring('sight', 'visibility.viewRange', ranges.viewRange, 256, 0);
}

const double _widest = 72;
