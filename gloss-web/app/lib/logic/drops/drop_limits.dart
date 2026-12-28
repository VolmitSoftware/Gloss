import '../../model/gloss_real_drops.dart';

/// [look] with every number of the movement inside the limits that
/// `RealDropSettingsDoc` holds it to.
GlossRealDropPresentation realDropAsRead(GlossRealDropPresentation look) {
  final GlossRealDropLimits limits = look.limits;
  final GlossRealDropScale scale = look.scale;
  final GlossRealDropMotion motion = look.motion;
  final GlossRealDropLanding landing = look.landing;
  final GlossRealDropPhysics? physics = look.physics;
  return GlossRealDropPresentation(
    limits: GlossRealDropLimits(
      updateIntervalTicks: limits.updateIntervalTicks.clamp(1, 20),
      settledPollIntervalTicks: limits.settledPollIntervalTicks.clamp(2, 200),
      maxVisualsPerStack: limits.maxVisualsPerStack.clamp(1, 5),
      maxVisualsPerChunk: limits.maxVisualsPerChunk.clamp(8, 1024),
      viewRange: limits.viewRange.clamp(4, 128),
      spread: limits.spread.clamp(0, 1),
    ),
    scale: GlossRealDropScale(
      defaultScale: scale.defaultScale.clamp(.05, 2),
      flatItems: scale.flatItems.clamp(.05, 2),
      thinBlocks: scale.thinBlocks.clamp(.05, 2),
    ),
    motion: GlossRealDropMotion(
      tumble: motion.tumble,
      speedMultiplier: motion.speedMultiplier.clamp(.1, 4),
      degreesPerSecondX: motion.degreesPerSecondX.clamp(-1440, 1440),
      degreesPerSecondY: motion.degreesPerSecondY.clamp(-1440, 1440),
      degreesPerSecondZ: motion.degreesPerSecondZ.clamp(-1440, 1440),
      variance: motion.variance.clamp(0, 1),
      changeOnBounce: motion.changeOnBounce,
      velocityInfluence: motion.velocityInfluence.clamp(0, 4),
      submergedSpinMultiplier: motion.submergedSpinMultiplier.clamp(0, 1),
      groundRollMultiplier: motion.groundRollMultiplier.clamp(0, 4),
    ),
    landing: GlossRealDropLanding(
      mode: landing.mode,
      tiltDegrees: landing.tiltDegrees.clamp(0, 45),
      randomYaw: landing.randomYaw,
      transitionTicks: landing.transitionTicks.clamp(0, 20),
      faceAttraction: landing.faceAttraction.clamp(0, 1),
      movingFaceAttraction: landing.movingFaceAttraction.clamp(0, 1),
      alignmentDegrees: landing.alignmentDegrees.clamp(.05, 10),
      settleDelayTicks: landing.settleDelayTicks.clamp(0, 100),
    ),
    physics: physics == null
        ? null
        : GlossRealDropPhysics(
            enabled: physics.enabled,
            gravityMultiplier: physics.gravityMultiplier.clamp(0, 4),
            bounce: physics.bounce.clamp(0, .9),
            waterBuoyancy: physics.waterBuoyancy.clamp(0, 1),
            waterDrag: physics.waterDrag.clamp(0, 1),
          ),
    labels: look.labels,
    filters: look.filters,
    script: look.script,
    animation: look.animation,
    particleLayers: look.particleLayers,
  );
}
