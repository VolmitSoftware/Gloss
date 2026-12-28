/// Which `display` transform a stage draws a model with.
///
/// Drops are `fixed` (`RealDropService.java:316` sets
/// `ItemDisplayTransform.FIXED`), menu item icons are `none`
/// (`MenuIcon.itemDisplay` leaves the type byte at 0). The client falls back
/// from a left hand to the right hand entry when the model has only one.
library;

import 'mc_model_json.dart';
import 'mc_model_resolver.dart';

enum McDisplayPose {
  none,
  fixed,
  gui,
  ground,
  head,
  thirdPersonRightHand,
  thirdPersonLeftHand,
  firstPersonRightHand,
  firstPersonLeftHand;

  String get key => switch (this) {
    McDisplayPose.none => 'none',
    McDisplayPose.fixed => 'fixed',
    McDisplayPose.gui => 'gui',
    McDisplayPose.ground => 'ground',
    McDisplayPose.head => 'head',
    McDisplayPose.thirdPersonRightHand => 'thirdperson_righthand',
    McDisplayPose.thirdPersonLeftHand => 'thirdperson_lefthand',
    McDisplayPose.firstPersonRightHand => 'firstperson_righthand',
    McDisplayPose.firstPersonLeftHand => 'firstperson_lefthand',
  };
}

McDisplayTransformJson? mcDisplayTransform(
  McResolvedModel model,
  McDisplayPose pose,
) {
  if (pose == McDisplayPose.none) return null;
  final McDisplayTransformJson? own = model.display[pose.key];
  if (own != null) return own;
  return switch (pose) {
    McDisplayPose.thirdPersonLeftHand => model.display['thirdperson_righthand'],
    McDisplayPose.firstPersonLeftHand => model.display['firstperson_righthand'],
    _ => null,
  };
}
