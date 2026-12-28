import 'package:block_stage/block_stage.dart' show Eye;

import '../../logic/color_value.dart';
import '../../logic/waypoint_dot.dart';
import '../../logic/world/waypoints.dart';
import '../../mc/scene/mc_math.dart';
import '../../model/gloss_waypoint.dart';
import '../../property/property_context.dart';
import '../../stage/hud/parts/hotbar.dart';
import 'waypoint_styles.dart';

/// 0xRRGGBB, white for one that cannot be read.
int waypointColor(GlossWaypointDoc doc) =>
    switch (huiParseHexColor(doc.color)) {
      HuiColorParts(:final int r, :final int g, :final int b) =>
        r << 16 | g << 8 | b,
      null => 0xFFFFFF,
    };

/// What the client is told of [doc] at [place] while its player looks from
/// [eye]. `waypointChanges` says when it is told again.
SeenWaypoint seenWaypoint(
  GlossWaypointDoc doc,
  PropertyContext part, {
  required String id,
  required McVec3 place,
  required McVec3 eye,
}) => SeenWaypoint(
  id,
  place,
  eye: eye,
  range: doc.range,
  color: waypointColor(doc),
  style: waypointStyleShown(
    doc.style,
    fallback: doc.fallbackStyle,
    packLoaded: WaypointStyles.of(part.workspace).find(doc.style) != null,
  ),
);

/// Where [seen] is for [eye].
WaypointDot waypointWay(SeenWaypoint seen, Eye eye) => WaypointDot.of(
  seen,
  eye: McVec3(eye.place.x, eye.place.y, eye.place.z),
  yaw: eye.yaw,
  pitch: eye.pitch,
  fieldOfView: eye.fieldOfView,
);

/// The picture of [seen] on the locator bar of [eye].
HudDot waypointDot(
  GlossWaypointDoc doc,
  SeenWaypoint seen,
  Eye eye,
  PropertyContext part, {
  Object? id,
  String? label,
  void Function()? onPress,
}) {
  final WaypointDot dot = waypointWay(seen, eye);
  final WaypointLook look = switch (seen.style) {
    'minecraft:default' => WaypointLook.plain,
    'minecraft:bowtie' => WaypointLook.bowtie,
    final String style =>
      WaypointStyles.of(part.workspace).find(style) ?? WaypointLook.plain,
  };
  final String sprite = look.spriteAt(dot.distance);
  return HudDot(
    dot.angle,
    sprite: sprite,
    address: switch (look.imageOf(sprite)) {
      final String image => part.workspace.images.byPath(image)?.dataUri,
      null => null,
    },
    color: seen.color,
    pitch: dot.pitch,
    id: id,
    label: label,
    onPress: onPress,
  );
}
