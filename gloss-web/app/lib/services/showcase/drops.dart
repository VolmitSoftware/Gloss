part of '../showcase_randomizer.dart';

/// A coherent character for the drop settings, so one press gives a look
/// rather than five sliders of noise. Every band stays inside the ranges
/// `real_drop_validation.dart` reports on.
enum RealDropShowcaseArchetype {
  ricochet,
  groundRoll,
  buoyant,
  hoverRelease,
  materialReactive,
}

final class _DropProfile {
  const _DropProfile({
    required this.archetype,
    required this.tumble,
    required this.speed,
    required this.rate,
    required this.landing,
    required this.tilt,
    required this.scale,
    required this.labels,
    required this.spread,
  });

  final RealDropShowcaseArchetype archetype;
  final bool tumble;

  /// `motion.speedMultiplier` band.
  final (double, double) speed;

  /// Band each `motion.degreesPerSecond*` is drawn from.
  final (double, double) rate;

  final String landing;

  /// `landing.tiltDegrees` band.
  final (double, double) tilt;

  /// `scale.defaultScale` band; the other two families follow it.
  final (double, double) scale;

  /// Label display scale band, or null for a stage with no labels at all.
  final (double, double)? labels;

  final (double, double) spread;
}

const List<_DropProfile> _dropProfiles = <_DropProfile>[
  // Slow, upright, oversized labels: loot you are meant to read from across
  // the room.
  _DropProfile(
    archetype: RealDropShowcaseArchetype.hoverRelease,
    tumble: true,
    speed: (0.3, 0.8),
    rate: (30, 90),
    landing: 'UPRIGHT',
    tilt: (0, 6),
    scale: (0.45, 0.7),
    labels: (1.0, 1.6),
    spread: (0.2, 0.45),
  ),
  // Fast and chaotic, the way a mined stack scatters.
  _DropProfile(
    archetype: RealDropShowcaseArchetype.ricochet,
    tumble: true,
    speed: (1.6, 3.2),
    rate: (200, 520),
    landing: 'NATURAL',
    tilt: (12, 32),
    scale: (0.3, 0.5),
    labels: (0.6, 0.9),
    spread: (0.35, 0.85),
  ),
  // Everything lies flat and close: a tidy counter of items.
  _DropProfile(
    archetype: RealDropShowcaseArchetype.materialReactive,
    tumble: false,
    speed: (0.5, 1.2),
    rate: (0, 40),
    landing: 'FLAT',
    tilt: (0, 4),
    scale: (0.5, 0.9),
    labels: (0.7, 1.0),
    spread: (0.05, 0.2),
  ),
  // No labels, small models, quiet ground clutter.
  _DropProfile(
    archetype: RealDropShowcaseArchetype.buoyant,
    tumble: true,
    speed: (0.6, 1.4),
    rate: (60, 200),
    landing: 'NATURAL',
    tilt: (4, 14),
    scale: (0.18, 0.32),
    labels: null,
    spread: (0.1, 0.3),
  ),
  // The shipped feel, widened: fast tumble, natural landing, readable labels.
  _DropProfile(
    archetype: RealDropShowcaseArchetype.groundRoll,
    tumble: true,
    speed: (1.0, 1.9),
    rate: (90, 260),
    landing: 'NATURAL',
    tilt: (6, 18),
    scale: (0.35, 0.55),
    labels: (0.75, 1.1),
    spread: (0.12, 0.4),
  ),
];

GlossRealDropSettingsDoc buildRandomRealDropShowcase(
  GlossRealDropSettingsDoc current,
  math.Random random, {
  RealDropShowcaseArchetype? archetype,
}) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final _DropProfile profile = archetype == null
      ? showcasePick(random, _dropProfiles)
      : _dropProfiles.firstWhere(
          (_DropProfile candidate) => candidate.archetype == archetype,
        );
  final GlossRealDropSettingsDoc doc = GlossRealDropSettingsDoc(
    revision: current.revision,
  );
  doc.show = showcaseShow(random);
  final GlossRealDropPresentation presentation = doc.presentation;

  presentation.limits
    ..updateIntervalTicks = 1 + random.nextInt(4)
    ..settledPollIntervalTicks = 10 + random.nextInt(51)
    ..maxVisualsPerStack = 1 + random.nextInt(glossRealDropOffsets.length)
    ..maxVisualsPerChunk = 32 + random.nextInt(225)
    ..viewRange = _band(random, (16, 64), 0)
    ..spread = _band(random, profile.spread, 2);

  final double base = _band(random, profile.scale, 2);
  presentation.scale
    ..defaultScale = base
    ..flatItems = _round2(
      (base * (1.3 + random.nextDouble() * 0.6)).clamp(0.05, 2),
    )
    ..thinBlocks = _round2(
      (base * (0.8 + random.nextDouble() * 0.5)).clamp(0.05, 2),
    );

  presentation.motion
    ..tumble = profile.tumble
    ..speedMultiplier = _band(random, profile.speed, 2)
    ..degreesPerSecondX = _band(random, profile.rate, 0)
    ..degreesPerSecondY = _band(random, profile.rate, 0)
    ..degreesPerSecondZ = _band(random, profile.rate, 0)
    ..variance = _round2(random.nextDouble() * 0.8)
    ..changeOnBounce = random.nextBool();

  presentation.landing
    ..mode = profile.landing
    ..tiltDegrees = _band(random, profile.tilt, 0)
    ..randomYaw = random.nextBool()
    ..transitionTicks = random.nextInt(13);

  final (double, double)? labelScale = profile.labels;
  final HuiIconStyle labelStyle = showcaseDisplayStyle(random, mood);
  final double size = labelScale == null ? 0.85 : _band(random, labelScale, 2);
  labelStyle.scaleX = size;
  labelStyle.scaleY = size * _band(random, (0.7, 1.3), 2);
  labelStyle.scaleZ = size;
  presentation.labels
    ..enabled = labelScale != null
    ..yOffset = _round2(0.2 + random.nextDouble() * 1.1)
    ..style = labelStyle
    ..box = showcaseBox(random, mood);
  _randomizeDropLabelText(presentation.labels, random, mood);

  presentation.filters
    ..onlyPlayerDrops = random.nextInt(4) == 0
    ..disabledWorlds = random.nextBool()
        ? <String>[]
        : <String>[showcasePick(random, showcaseWorlds)]
    ..materialBlacklist = showcasePick(random, const <List<String>>[
      <String>['BEDROCK', 'BARRIER'],
      <String>['BEDROCK', 'BARRIER', 'LIGHT', 'STRUCTURE_VOID'],
      <String>['BEDROCK', 'BARRIER', 'COBBLESTONE', 'DIRT'],
      <String>['BEDROCK'],
    ]);

  _applyDropArchetype(doc, profile.archetype, random);
  presentation.physics = _buildDropPhysics(
    archetype ?? showcasePick(random, RealDropShowcaseArchetype.values),
    random,
  );
  presentation.script = _buildDropScript(
    archetype ?? showcasePick(random, RealDropShowcaseArchetype.values),
    mood,
    random,
  );
  presentation.animation = _buildDropAnimation(
    archetype ?? showcasePick(random, RealDropShowcaseArchetype.values),
    mood,
    random,
  );
  if (archetype == null) {
    _extendDropAnimation(presentation.animation!, random);
    doc.audience.when = showcasePick(random, <String>[
      'true',
      "viewer.world != 'quiet_world'",
      "hasPermission('viewer', 'gloss.drops.view')",
    ]);
    final int variantCount = 1 + random.nextInt(4);
    for (int index = 0; index < variantCount; index++) {
      final GlossRealDropPresentation variant = presentation.copy();
      variant.animation = random.nextBool()
          ? null
          : GlossRealDropAnimation(
              enabled: true,
              profiles: <GlossRealDropAnimationProfile>[
                GlossRealDropAnimationProfile(
                  id: 'variant-$index',
                  clips: <GlossRealDropAnimationClip>[_spawnRevealClip(random)],
                ),
              ],
            );
      variant.labels.style = showcaseDisplayStyle(random, mood);
      variant.labels.box = showcaseBox(random, mood);
      _randomizeDropLabelText(variant.labels, random, mood);
      variant.scale.defaultScale = _band(random, (0.1, 1.8), 2);
      variant.physics = _buildDropPhysics(
        showcasePick(random, RealDropShowcaseArchetype.values),
        random,
      );
      variant.particleLayers = showcaseParticleLayers(
        random,
        mood,
        count: 1,
        scopes: <String>['projection', 'model', 'label', 'local'],
      );
      doc.variants.add(
        GlossRealDropVariant(
          id: 'audience-$index',
          priority: 10 + index * 10,
          when: showcasePick(random, <String>[
            "viewer.world == 'world_nether'",
            'viewer.healthPercent < 40',
            "inGroup('viewer', 'vip')",
            "hasPermission('viewer', 'gloss.drops.special')",
          ]),
          presentation: variant,
        ),
      );
    }
  }
  presentation.particleLayers = showcaseParticleLayers(
    random,
    mood,
    scopes: <String>['projection', 'model', 'label', 'local'],
  );

  return doc;
}

/// Label wording for one presentation. Layout, colour, per-material names and
/// bundle lines are drawn from the same mood so a press reads as one voice.
void _randomizeDropLabelText(
  GlossRealDropLabels labels,
  math.Random random,
  ShowcaseMood mood,
) {
  labels
    ..format = _randomDropLabelFormat(random, mood)
    ..useItemDisplayNames = random.nextInt(3) == 0
    ..names = _randomDropLabelNames(random, mood)
    ..bundle = _randomDropLabelBundle(random, mood);
}

String _randomDropLabelFormat(math.Random random, ShowcaseMood mood) {
  final String glyph = showcasePick(random, mood.glyphs);
  return switch (random.nextInt(9)) {
    0 => glossRealDropLabelFormatDefault,
    1 => '&f{type} &8x{count}',
    2 => '${mood.legacy}{type} &8({count})',
    3 => '${mood.legacy}$glyph &f{type} &7x{count}',
    4 =>
      '<gradient:${mood.primary}:${mood.secondary}>{type}</gradient> &7x{count}',
    5 => '&f{count} &7{type}',
    6 => '${showcaseColorEffect(random, mood).text}{type} &8· &7{count}',
    7 => '<bold><${mood.primary}>{count}</${mood.primary}></bold> &f{type}',
    _ => '${mood.legacy}&l{type}&r &7x{count}',
  };
}

Map<String, String> _randomDropLabelNames(
  math.Random random,
  ShowcaseMood mood,
) {
  final List<ShowcaseDrop> drops = List<ShowcaseDrop>.of(showcaseDrops)
    ..shuffle(random);
  return <String, String>{
    for (final ShowcaseDrop drop in drops.take(random.nextInt(4)))
      drop.registryName: switch (random.nextInt(3)) {
        0 => drop.displayName,
        1 => '${mood.legacy}${drop.displayName}',
        _ =>
          '${mood.legacy}${showcasePick(random, mood.glyphs)} '
              '&f${glossDropMaterialName(drop.registryName)}',
      },
  };
}

GlossRealDropLabelBundle _randomDropLabelBundle(
  math.Random random,
  ShowcaseMood mood,
) {
  final String glyph = showcasePick(random, mood.glyphs);
  return GlossRealDropLabelBundle(
    format: showcasePick(random, <String>[
      glossRealDropBundleFormatDefault,
      '${mood.legacy}Bundle &8[&7{total}&8] &7{contents}',
      '&f{total} items&8: &7{contents}',
    ]),
    entryLimit: 1 + random.nextInt(5),
    vertical: random.nextInt(4) != 0,
    headerFormat: showcasePick(random, <String>[
      glossRealDropBundleHeaderFormatDefault,
      '${mood.legacy}&lBundle &7· {total}',
      '${mood.legacy}$glyph &f{total} items',
    ]),
    entryFormat: showcasePick(random, <String>[
      glossRealDropBundleEntryFormatDefault,
      '&8› &f{type} &7x{count}',
      '${mood.legacy}{count} &f{type}',
    ]),
    moreFormat: showcasePick(random, <String>[
      glossRealDropBundleMoreFormatDefault,
      '&8…and {remaining} more',
      '&7+{remaining}',
    ]),
  );
}

void _extendDropAnimation(
  GlossRealDropAnimation animation,
  math.Random random,
) {
  for (final GlossRealDropAnimationProfile profile in animation.profiles.take(
    1,
  )) {
    final int count = 1 + random.nextInt(2);
    for (int index = 0; index < count; index++) {
      final List<GlossRealDropAnimationTarget> targets =
          List<GlossRealDropAnimationTarget>.of(
            GlossRealDropAnimationTarget.values,
          )..shuffle(random);
      final double duration = (8 + random.nextInt(73)).toDouble();
      profile.clips.add(
        GlossRealDropAnimationClip(
          trigger: showcasePick(random, GlossRealDropAnimationTrigger.values),
          durationTicks: duration,
          loop: random.nextBool(),
          tracks: <GlossRealDropAnimationTrack>[
            for (final GlossRealDropAnimationTarget target in targets.take(
              2 + random.nextInt(3),
            ))
              _randomDropTrack(target, duration, random),
          ],
        ),
      );
    }
  }
}

GlossRealDropAnimationTrack _randomDropTrack(
  GlossRealDropAnimationTarget target,
  double duration,
  math.Random random,
) {
  final bool absolute = <GlossRealDropAnimationTarget>[
    GlossRealDropAnimationTarget.visible,
    GlossRealDropAnimationTarget.physics,
    GlossRealDropAnimationTarget.glow,
    GlossRealDropAnimationTarget.lightLevel,
  ].contains(target);
  final bool scale = <GlossRealDropAnimationTarget>[
    GlossRealDropAnimationTarget.scaleX,
    GlossRealDropAnimationTarget.scaleY,
    GlossRealDropAnimationTarget.scaleZ,
  ].contains(target);
  final double resting =
      scale ||
          target == GlossRealDropAnimationTarget.visible ||
          target == GlossRealDropAnimationTarget.physics
      ? 1
      : 0;
  final double peak = switch (target) {
    GlossRealDropAnimationTarget.visible ||
    GlossRealDropAnimationTarget.physics => 0,
    GlossRealDropAnimationTarget.glow => _argb(
      showcasePick(random, showcaseMoods).primary,
    ),
    GlossRealDropAnimationTarget.lightLevel =>
      (1 + random.nextInt(15)).toDouble(),
    GlossRealDropAnimationTarget.scaleX ||
    GlossRealDropAnimationTarget.scaleY ||
    GlossRealDropAnimationTarget.scaleZ => _band(random, (0.2, 2.4), 2),
    GlossRealDropAnimationTarget.rotationX ||
    GlossRealDropAnimationTarget.rotationY ||
    GlossRealDropAnimationTarget.rotationZ => _band(random, (-1080, 1080), 0),
    _ => _band(random, (-0.75, 0.75), 2),
  };
  return _track(
    target,
    absolute
        ? GlossRealDropAnimationBlend.replace
        : showcasePick(random, <GlossRealDropAnimationBlend>[
            GlossRealDropAnimationBlend.replace,
            scale
                ? GlossRealDropAnimationBlend.multiply
                : GlossRealDropAnimationBlend.add,
          ]),
    <GlossRealDropAnimationKeyframe>[
      _key(0, resting),
      _key(
        duration / 2,
        peak,
        easing: showcasePick(random, GlossRealDropAnimationEasing.values),
      ),
      _key(
        duration,
        resting,
        easing: showcasePick(random, GlossRealDropAnimationEasing.values),
      ),
    ],
  );
}

void _applyDropArchetype(
  GlossRealDropSettingsDoc doc,
  RealDropShowcaseArchetype archetype,
  math.Random random,
) {
  final GlossRealDropPresentation presentation = doc.presentation;
  switch (archetype) {
    case RealDropShowcaseArchetype.ricochet:
      presentation.motion
        ..velocityInfluence = _band(random, (1.1, 2.4), 2)
        ..submergedSpinMultiplier = _band(random, (0.2, 0.5), 2)
        ..groundRollMultiplier = _band(random, (1.2, 2.4), 2);
      presentation.landing
        ..faceAttraction = _band(random, (0.35, 0.6), 2)
        ..movingFaceAttraction = _band(random, (0.05, 0.2), 2)
        ..alignmentDegrees = _band(random, (0.25, 0.8), 2)
        ..settleDelayTicks = 3 + random.nextInt(6);
    case RealDropShowcaseArchetype.groundRoll:
      presentation.motion
        ..velocityInfluence = _band(random, (0.7, 1.6), 2)
        ..submergedSpinMultiplier = _band(random, (0.2, 0.45), 2)
        ..groundRollMultiplier = _band(random, (1.4, 3.2), 2);
      presentation.landing
        ..faceAttraction = _band(random, (0.45, 0.75), 2)
        ..movingFaceAttraction = _band(random, (0.04, 0.18), 2)
        ..alignmentDegrees = _band(random, (0.2, 0.65), 2)
        ..settleDelayTicks = 4 + random.nextInt(7);
    case RealDropShowcaseArchetype.buoyant:
      presentation.motion
        ..velocityInfluence = _band(random, (0.3, 0.9), 2)
        ..submergedSpinMultiplier = _band(random, (0.08, 0.3), 2)
        ..groundRollMultiplier = _band(random, (0.6, 1.3), 2);
      presentation.landing
        ..faceAttraction = _band(random, (0.45, 0.7), 2)
        ..movingFaceAttraction = _band(random, (0.08, 0.22), 2)
        ..alignmentDegrees = _band(random, (0.35, 1.0), 2)
        ..settleDelayTicks = 3 + random.nextInt(6);
    case RealDropShowcaseArchetype.hoverRelease:
      presentation.motion
        ..velocityInfluence = _band(random, (0.5, 1.2), 2)
        ..submergedSpinMultiplier = _band(random, (0.15, 0.4), 2)
        ..groundRollMultiplier = _band(random, (0.7, 1.5), 2);
      presentation.landing
        ..faceAttraction = _band(random, (0.55, 0.82), 2)
        ..movingFaceAttraction = _band(random, (0.08, 0.24), 2)
        ..alignmentDegrees = _band(random, (0.2, 0.7), 2)
        ..settleDelayTicks = 3 + random.nextInt(5);
    case RealDropShowcaseArchetype.materialReactive:
      presentation.motion
        ..velocityInfluence = _band(random, (0.2, 0.8), 2)
        ..submergedSpinMultiplier = _band(random, (0.1, 0.35), 2)
        ..groundRollMultiplier = _band(random, (0.4, 1.0), 2);
      presentation.landing
        ..faceAttraction = _band(random, (0.6, 0.88), 2)
        ..movingFaceAttraction = _band(random, (0.12, 0.3), 2)
        ..alignmentDegrees = _band(random, (0.15, 0.55), 2)
        ..settleDelayTicks = 2 + random.nextInt(5);
  }
}

GlossRealDropPhysics _buildDropPhysics(
  RealDropShowcaseArchetype archetype,
  math.Random random,
) => switch (archetype) {
  RealDropShowcaseArchetype.ricochet => GlossRealDropPhysics(
    enabled: true,
    gravityMultiplier: _band(random, (0.8, 1.35), 2),
    bounce: _band(random, (0.5, 0.82), 2),
    waterBuoyancy: _band(random, (0, 0.12), 2),
    waterDrag: _band(random, (0.05, 0.25), 2),
  ),
  RealDropShowcaseArchetype.groundRoll => GlossRealDropPhysics(
    enabled: true,
    gravityMultiplier: _band(random, (0.9, 1.45), 2),
    bounce: _band(random, (0.04, 0.18), 2),
    waterBuoyancy: _band(random, (0, 0.1), 2),
    waterDrag: _band(random, (0.1, 0.35), 2),
  ),
  RealDropShowcaseArchetype.buoyant => GlossRealDropPhysics(
    enabled: true,
    gravityMultiplier: _band(random, (0.55, 0.95), 2),
    bounce: _band(random, (0.08, 0.25), 2),
    waterBuoyancy: _band(random, (0.18, 0.48), 2),
    waterDrag: _band(random, (0.35, 0.78), 2),
  ),
  RealDropShowcaseArchetype.hoverRelease => GlossRealDropPhysics(
    enabled: true,
    gravityMultiplier: _band(random, (0.8, 1.15), 2),
    bounce: _band(random, (0.12, 0.34), 2),
    waterBuoyancy: _band(random, (0.05, 0.2), 2),
    waterDrag: _band(random, (0.18, 0.45), 2),
  ),
  RealDropShowcaseArchetype.materialReactive => GlossRealDropPhysics(
    enabled: true,
    gravityMultiplier: _band(random, (0.85, 1.25), 2),
    bounce: _band(random, (0.08, 0.3), 2),
    waterBuoyancy: _band(random, (0, 0.15), 2),
    waterDrag: _band(random, (0.1, 0.4), 2),
  ),
};

GlossRealDropScript _buildDropScript(
  RealDropShowcaseArchetype archetype,
  ShowcaseMood mood,
  math.Random random,
) {
  final double rate = _band(random, (1.6, 4.8), 2);
  final double amplitude = _band(random, (0.04, 0.18), 2);
  final String glow = mood.primary;
  switch (archetype) {
    case RealDropShowcaseArchetype.ricochet:
      return GlossRealDropScript(
        enabled: true,
        vars: <GlossRealDropScriptVar>[
          GlossRealDropScriptVar(
            name: 'energy',
            expression: 'min(1, impactSpeed * ${_band(random, (1.4, 2.8), 2)})',
          ),
          GlossRealDropScriptVar(
            name: 'wobble',
            expression: 'sin(t * $rate + index * 0.8)',
          ),
        ],
        offset: GlossRealDropScriptAxis(
          neutral: '0',
          y: 'onGround ? energy * (wobble + 1) * $amplitude : 0',
        ),
        rotation: GlossRealDropScriptAxis(
          neutral: '0',
          z: 'wobble * ${_band(random, (8, 24), 1)}',
        ),
        scale: GlossRealDropScriptAxis(
          neutral: '1',
          x: '1 + energy * $amplitude',
          y: '1 - energy * $amplitude',
          z: '1 + energy * $amplitude',
        ),
        glow: "materialMatches('*_PICKAXE') ? $glow : 0",
      );
    case RealDropShowcaseArchetype.groundRoll:
      return GlossRealDropScript(
        enabled: true,
        vars: <GlossRealDropScriptVar>[
          GlossRealDropScriptVar(
            name: 'spacing',
            expression: 'index - (count - 1) / 2',
          ),
          GlossRealDropScriptVar(
            name: 'rollPulse',
            expression: 'sin(stateTime * $rate + index)',
          ),
        ],
        offset: GlossRealDropScriptAxis(
          neutral: '0',
          x: 'settled ? spacing * $amplitude : 0',
          y: 'onGround ? (rollPulse + 1) * ${_round2(amplitude / 3)} : 0',
        ),
        rotation: GlossRealDropScriptAxis(
          neutral: '0',
          y: 'settled ? spacing * ${_band(random, (4, 14), 1)} : 0',
        ),
        scale: GlossRealDropScriptAxis(neutral: '1'),
      );
    case RealDropShowcaseArchetype.buoyant:
      return GlossRealDropScript(
        enabled: true,
        vars: <GlossRealDropScriptVar>[
          GlossRealDropScriptVar(
            name: 'drift',
            expression: 't * $rate + index * 1.7',
          ),
          GlossRealDropScriptVar(name: 'bob', expression: 'sin(drift)'),
        ],
        offset: GlossRealDropScriptAxis(
          neutral: '0',
          x: 'inWater ? cos(drift) * $amplitude : 0',
          y: 'inWater ? bob * ${_round2(amplitude * 1.5)} : 0',
          z: 'inWater ? sin(drift * 0.7) * $amplitude : 0',
        ),
        rotation: GlossRealDropScriptAxis(
          neutral: '0',
          y: 'inWater ? bob * ${_band(random, (10, 28), 1)} : 0',
        ),
        scale: GlossRealDropScriptAxis(
          neutral: '1',
          x: 'inWater ? 1 + bob * ${_round2(amplitude / 2)} : 1',
          z: 'inWater ? 1 - bob * ${_round2(amplitude / 2)} : 1',
        ),
        glow: "materialMatches('*_LANTERN') ? $glow : 0",
      );
    case RealDropShowcaseArchetype.hoverRelease:
      return GlossRealDropScript(
        enabled: true,
        vars: <GlossRealDropScriptVar>[
          GlossRealDropScriptVar(
            name: 'orbit',
            expression: 't * $rate + index * 2.1',
          ),
          GlossRealDropScriptVar(
            name: 'lift',
            expression: '(sin(orbit) + 1) * $amplitude',
          ),
        ],
        offset: GlossRealDropScriptAxis(
          neutral: '0',
          x: 'cos(orbit) * $amplitude',
          y: 'lift',
          z: 'sin(orbit) * $amplitude',
        ),
        rotation: GlossRealDropScriptAxis(
          neutral: '0',
          y: 't * ${_band(random, (45, 120), 0)}',
        ),
        scale: GlossRealDropScriptAxis(
          neutral: '1',
          x: '1 + sin(orbit) * ${_round2(amplitude / 2)}',
          z: '1 - sin(orbit) * ${_round2(amplitude / 2)}',
        ),
        glow: "materialMatches('DIAMOND*') ? $glow : 0",
      );
    case RealDropShowcaseArchetype.materialReactive:
      return GlossRealDropScript(
        enabled: true,
        vars: <GlossRealDropScriptVar>[
          GlossRealDropScriptVar(
            name: 'rarity',
            expression:
                "materialMatches('DIAMOND*') ? 1 : "
                "(materialMatches('*_LANTERN') ? 0.7 : 0.25)",
          ),
          GlossRealDropScriptVar(
            name: 'pulse',
            expression: '(sin(t * $rate + index) + 1) / 2',
          ),
        ],
        offset: GlossRealDropScriptAxis(
          neutral: '0',
          y: 'settled ? pulse * rarity * $amplitude : 0',
        ),
        rotation: GlossRealDropScriptAxis(
          neutral: '0',
          y: 'settled ? pulse * rarity * ${_band(random, (8, 22), 1)} : 0',
        ),
        scale: GlossRealDropScriptAxis(
          neutral: '1',
          x: '1 + pulse * rarity * ${_round2(amplitude / 2)}',
          y: '1 + pulse * rarity * ${_round2(amplitude / 2)}',
          z: '1 + pulse * rarity * ${_round2(amplitude / 2)}',
        ),
        glow: 'rarity > 0.6 ? $glow : 0',
        visible: "materialIs('BARRIER') == false",
      );
  }
}
