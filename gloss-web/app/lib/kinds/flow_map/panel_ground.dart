import 'package:block_stage/block_stage.dart';

import '../../logic/world/panel_place.dart';
import '../../mc/scene/mc_math.dart' show McVec3;
import '../../model/model.dart' show HuiMenu;
import '../../model/runtime_panel_definition.dart';
import '../../preview/menu_place.dart';
import '../../stage/world_meadow.dart';

/// Which place of the world the middle of the stage stands for.
///
/// It stays while the panel moves a little, so that a drag moves the panel and
/// not the meadow under it. Further away the meadow comes along.
final class PanelGround {
  PanelGround._(this.x, this.y, this.z);

  /// The ground is the first whole block that leaves one free under [middle],
  /// the middle of the menu in the world.
  factory PanelGround.of(Vector3 middle, [PanelGround? before]) =>
      before != null && before._holds(middle)
      ? before
      : PanelGround._(middle.x, (middle.y - 1).floorToDouble(), middle.z);

  final double x, y, z;

  static const double _wide = 8, _high = 6;

  bool _holds(Vector3 at) =>
      (at.x - x).abs() <= _wide &&
      (at.z - z).abs() <= _wide &&
      at.y >= y &&
      at.y - y <= _high;

  Vector3 get _shift => MeadowPlace.spawn - Vector3(x, y, z);

  /// Where a place of the world is on the stage, and back.
  Vector3 onStage(Vector3 place) => place + _shift;
  Vector3 inWorld(Vector3 place) => place - _shift;
}

/// Where the menu of a panel hangs (`PanelPlacement.menuTransform`).
MenuPlace panelMenuPlace(
  HuiMenu menu,
  RuntimePanelTransform at, {
  required Vector3 place,
  required double uiScale,
}) => MenuPlace.of(
  menu.offset,
  place,
  yaw: at.yaw,
  pitch: at.pitch,
  roll: at.roll,
  scale: at.scale * uiScale,
);

/// The transform of [board] for a player whose feet are at [feet]. One that
/// follows him is counted from there.
RuntimePanelTransform panelTransformFor(
  RuntimePanelDefinition board, {
  required Vector3 feet,
  required double yaw,
  double pitch = 0,
}) => followedPanel(
  board.transform,
  board.follow,
  feet: McVec3(feet.x, feet.y, feet.z),
  yaw: yaw,
  pitch: pitch,
);
