import 'dart:math' as math;

import '../../mc/scene/mc_math.dart';
import '../../model/runtime_panel_definition.dart';

/// Blocks at which a new panel is seen and pressed (`PanelVisibility`).
const double panelViewRange = 64;
const double panelPressRange = 8;

/// `PanelReach.within`: a panel exactly at the edge still counts.
bool panelWithin(double distance, double range) =>
    distance * distance <= range * range;

/// Where a panel hangs that goes with a player, a port of
/// `PanelFollowTransform.resolve`. [feet], [yaw] and [pitch] are his.
RuntimePanelTransform followedPanel(
  RuntimePanelTransform own,
  RuntimePanelFollow follow, {
  required McVec3 feet,
  required double yaw,
  required double pitch,
}) {
  if (follow.mode != RuntimePanelFollowMode.player) return own;
  final bool turns = follow.rotation != RuntimePanelFollowRotation.fixed;
  final bool tilts = follow.rotation == RuntimePanelFollowRotation.full;
  final double tilt = tilts ? pitch * math.pi / 180 : 0;
  final double turn = turns ? -yaw * math.pi / 180 : 0;
  final double y = own.y * math.cos(tilt) - own.z * math.sin(tilt);
  final double z = own.y * math.sin(tilt) + own.z * math.cos(tilt);
  return own.copyWith(
    x: feet.x + own.x * math.cos(turn) + z * math.sin(turn),
    y: feet.y + y,
    z: feet.z - own.x * math.sin(turn) + z * math.cos(turn),
    yaw: turns ? yaw + own.yaw : own.yaw,
    pitch: tilts ? pitch + own.pitch : own.pitch,
  );
}
