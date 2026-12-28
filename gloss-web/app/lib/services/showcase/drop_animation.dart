part of '../showcase_randomizer.dart';

GlossRealDropAnimation _buildDropAnimation(
  RealDropShowcaseArchetype archetype,
  ShowcaseMood mood,
  math.Random random,
) {
  const String radianceMap = 'radiance';
  const String treasureMap = 'treasure';
  final Map<String, Map<String, GlossRealDropMaterialProperties>> maps =
      <String, Map<String, GlossRealDropMaterialProperties>>{
        radianceMap: <String, GlossRealDropMaterialProperties>{
          'SEA_LANTERN': GlossRealDropMaterialProperties(
            glow: _argb('#CFE6FF'),
            lightLevel: 15,
          ),
          '*_LANTERN': GlossRealDropMaterialProperties(
            glow: _argb(mood.secondary),
            lightLevel: 14,
          ),
          '*_CANDLE': GlossRealDropMaterialProperties(
            glow: _argb(mood.primary),
            lightLevel: 11,
          ),
          '*': GlossRealDropMaterialProperties(),
        },
      };
  if (archetype == RealDropShowcaseArchetype.materialReactive ||
      archetype == RealDropShowcaseArchetype.hoverRelease) {
    maps[treasureMap] = <String, GlossRealDropMaterialProperties>{
      'DIAMOND*': GlossRealDropMaterialProperties(
        glow: _argb(mood.secondary),
        lightLevel: 9,
      ),
      '*_PICKAXE': GlossRealDropMaterialProperties(
        glow: _argb(mood.primary),
        lightLevel: 6,
      ),
      'TRIDENT': GlossRealDropMaterialProperties(
        glow: _argb('#55FFFF'),
        lightLevel: 8,
      ),
      '*': GlossRealDropMaterialProperties(),
    };
  }

  final List<GlossRealDropAnimationClip> base = _dropAnimationClips(
    archetype,
    random,
  );
  final List<GlossRealDropAnimationProfile> profiles =
      <GlossRealDropAnimationProfile>[];
  switch (archetype) {
    case RealDropShowcaseArchetype.ricochet:
      profiles.add(
        GlossRealDropAnimationProfile(
          id: 'ricochet',
          materials: <String>['*'],
          clips: <GlossRealDropAnimationClip>[
            ...base,
            _materialPulseClip(
              GlossRealDropAnimationTrigger.bounce,
              radianceMap,
              random,
            ),
          ],
        ),
      );
    case RealDropShowcaseArchetype.groundRoll:
      profiles
        ..add(
          GlossRealDropAnimationProfile(
            id: 'rolling-blocks',
            priority: 20,
            materials: <String>['*_LOG', '*_SLAB', 'COBBLESTONE', 'STONE'],
            clips: <GlossRealDropAnimationClip>[
              ...base,
              _materialPulseClip(
                GlossRealDropAnimationTrigger.settle,
                radianceMap,
                random,
              ),
            ],
          ),
        )
        ..add(
          GlossRealDropAnimationProfile(
            id: 'rolling-fallback',
            materials: <String>['*'],
            clips: base,
          ),
        );
    case RealDropShowcaseArchetype.buoyant:
      profiles
        ..add(
          GlossRealDropAnimationProfile(
            id: 'buoyant-lights',
            priority: 30,
            materials: <String>['*_LANTERN', '*_CANDLE', 'SEA_LANTERN'],
            clips: <GlossRealDropAnimationClip>[
              ...base,
              _materialPulseClip(
                GlossRealDropAnimationTrigger.enterFluid,
                radianceMap,
                random,
              ),
            ],
          ),
        )
        ..add(
          GlossRealDropAnimationProfile(
            id: 'buoyant-fallback',
            materials: <String>['*'],
            clips: base,
          ),
        );
    case RealDropShowcaseArchetype.hoverRelease:
      profiles
        ..add(
          GlossRealDropAnimationProfile(
            id: 'hover-treasure',
            priority: 25,
            materials: <String>['DIAMOND*', '*_PICKAXE', 'TRIDENT'],
            clips: <GlossRealDropAnimationClip>[
              ...base,
              _materialPulseClip(
                GlossRealDropAnimationTrigger.spawn,
                treasureMap,
                random,
              ),
            ],
          ),
        )
        ..add(
          GlossRealDropAnimationProfile(
            id: 'hover-fallback',
            materials: <String>['*'],
            clips: base,
          ),
        );
    case RealDropShowcaseArchetype.materialReactive:
      profiles
        ..add(
          GlossRealDropAnimationProfile(
            id: 'reactive-lights',
            priority: 40,
            materials: <String>['*_LANTERN', '*_CANDLE', 'SEA_LANTERN'],
            clips: <GlossRealDropAnimationClip>[
              ...base,
              _materialPulseClip(
                GlossRealDropAnimationTrigger.impact,
                radianceMap,
                random,
              ),
            ],
          ),
        )
        ..add(
          GlossRealDropAnimationProfile(
            id: 'reactive-treasure',
            priority: 30,
            materials: <String>['DIAMOND*', '*_PICKAXE', 'TRIDENT'],
            clips: <GlossRealDropAnimationClip>[
              ...base,
              _materialPulseClip(
                GlossRealDropAnimationTrigger.settle,
                treasureMap,
                random,
              ),
            ],
          ),
        )
        ..add(
          GlossRealDropAnimationProfile(
            id: 'reactive-fallback',
            materials: <String>['*'],
            clips: base,
          ),
        );
  }
  return GlossRealDropAnimation(
    enabled: true,
    materialProperties: maps,
    profiles: profiles,
  );
}

List<GlossRealDropAnimationClip> _dropAnimationClips(
  RealDropShowcaseArchetype archetype,
  math.Random random,
) => switch (archetype) {
  RealDropShowcaseArchetype.ricochet => <GlossRealDropAnimationClip>[
    _spawnRevealClip(random),
    _impactClip(random),
    _bounceClip(random),
    _airborneClip(random),
  ],
  RealDropShowcaseArchetype.groundRoll => <GlossRealDropAnimationClip>[
    _spawnRevealClip(random),
    _rollingClip(random),
    _startRollClip(random),
    _settleClip(random),
  ],
  RealDropShowcaseArchetype.buoyant => <GlossRealDropAnimationClip>[
    _spawnRevealClip(random),
    _enterFluidClip(random),
    _submergedClip(random),
    _exitFluidClip(random),
  ],
  RealDropShowcaseArchetype.hoverRelease => <GlossRealDropAnimationClip>[
    _hoverReleaseClip(random),
    _settleClip(random),
  ],
  RealDropShowcaseArchetype.materialReactive => <GlossRealDropAnimationClip>[
    _spawnRevealClip(random),
    _impactClip(random),
    _settleClip(random),
  ],
};

GlossRealDropAnimationClip _spawnRevealClip(math.Random random) {
  final double duration = (14 + random.nextInt(9)).toDouble();
  final double peak = _round2(duration * 0.55);
  final double start = _band(random, (0.25, 0.65), 2);
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.spawn,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      for (final GlossRealDropAnimationTarget target
          in const <GlossRealDropAnimationTarget>[
            GlossRealDropAnimationTarget.scaleX,
            GlossRealDropAnimationTarget.scaleY,
            GlossRealDropAnimationTarget.scaleZ,
          ])
        _track(
          target,
          GlossRealDropAnimationBlend.multiply,
          <GlossRealDropAnimationKeyframe>[
            _key(0, start),
            _key(peak, 1.12, easing: GlossRealDropAnimationEasing.backOut),
            _key(duration, 1, easing: GlossRealDropAnimationEasing.easeOut),
          ],
        ),
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, _band(random, (0.3, 0.75), 2)),
          _key(duration, 0, easing: GlossRealDropAnimationEasing.easeOut),
        ],
      ),
    ],
  );
}

GlossRealDropAnimationClip _hoverReleaseClip(math.Random random) {
  final double holdStart = (7 + random.nextInt(4)).toDouble();
  final double release = holdStart + 24 + random.nextInt(10);
  final double duration = release + 10;
  final double small = _band(random, (0.12, 0.3), 2);
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.spawn,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      for (final GlossRealDropAnimationTarget target
          in const <GlossRealDropAnimationTarget>[
            GlossRealDropAnimationTarget.scaleX,
            GlossRealDropAnimationTarget.scaleY,
            GlossRealDropAnimationTarget.scaleZ,
          ])
        _track(
          target,
          GlossRealDropAnimationBlend.multiply,
          <GlossRealDropAnimationKeyframe>[
            _key(0, _band(random, (2.4, 4.2), 2)),
            _key(holdStart, small, easing: GlossRealDropAnimationEasing.easeIn),
            _key(release, small, easing: GlossRealDropAnimationEasing.hold),
            _key(duration, 1, easing: GlossRealDropAnimationEasing.backOut),
          ],
        ),
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(holdStart, _band(random, (1.0, 1.8), 2)),
          _key(
            release,
            _band(random, (1.0, 1.8), 2),
            easing: GlossRealDropAnimationEasing.hold,
          ),
          _key(duration, 0, easing: GlossRealDropAnimationEasing.easeInOut),
        ],
      ),
      _track(
        GlossRealDropAnimationTarget.physics,
        GlossRealDropAnimationBlend.replace,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 1, easing: GlossRealDropAnimationEasing.hold),
          _key(holdStart, 0, easing: GlossRealDropAnimationEasing.hold),
          _key(release, 0, easing: GlossRealDropAnimationEasing.hold),
          _key(release + 1, 1),
          _key(duration, 1),
        ],
      ),
      _track(
        GlossRealDropAnimationTarget.rotationX,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(release, 1080, easing: GlossRealDropAnimationEasing.easeInOut),
          _key(duration, 1440, easing: GlossRealDropAnimationEasing.easeOut),
        ],
      ),
    ],
  );
}

GlossRealDropAnimationClip _impactClip(math.Random random) {
  final double duration = (10 + random.nextInt(7)).toDouble();
  final double peak = _round2(duration * 0.35);
  final double squash = _band(random, (0.55, 0.78), 2);
  final double widen = _band(random, (1.12, 1.32), 2);
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.impact,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleX,
        peak,
        duration,
        widen,
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleY,
        peak,
        duration,
        squash,
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleZ,
        peak,
        duration,
        widen,
      ),
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(peak, _band(random, (0.08, 0.2), 2)),
          _key(duration, 0, easing: GlossRealDropAnimationEasing.easeOut),
        ],
      ),
    ],
  );
}

GlossRealDropAnimationClip _bounceClip(math.Random random) {
  final double duration = (12 + random.nextInt(8)).toDouble();
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.bounce,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      _track(
        GlossRealDropAnimationTarget.rotationZ,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(
            duration,
            random.nextBool() ? 360 : -360,
            easing: GlossRealDropAnimationEasing.easeOut,
          ),
        ],
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleY,
        _round2(duration * 0.3),
        duration,
        _band(random, (1.15, 1.35), 2),
      ),
    ],
  );
}

GlossRealDropAnimationClip _airborneClip(math.Random random) {
  final double duration = (24 + random.nextInt(17)).toDouble();
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.airborne,
    durationTicks: duration,
    loop: true,
    tracks: <GlossRealDropAnimationTrack>[
      _track(
        GlossRealDropAnimationTarget.rotationY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(duration, random.nextBool() ? 360 : -360),
        ],
      ),
    ],
  );
}

GlossRealDropAnimationClip _rollingClip(math.Random random) {
  final double duration = (18 + random.nextInt(13)).toDouble();
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.rolling,
    durationTicks: duration,
    loop: true,
    tracks: <GlossRealDropAnimationTrack>[
      _track(
        GlossRealDropAnimationTarget.rotationX,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[_key(0, 0), _key(duration, 360)],
      ),
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(duration / 2, _band(random, (0.04, 0.12), 2)),
          _key(duration, 0),
        ],
      ),
    ],
  );
}

GlossRealDropAnimationClip _startRollClip(math.Random random) {
  final double duration = (8 + random.nextInt(7)).toDouble();
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.startRoll,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleZ,
        duration / 2,
        duration,
        _band(random, (1.12, 1.28), 2),
      ),
    ],
  );
}

GlossRealDropAnimationClip _settleClip(math.Random random) {
  final double duration = (12 + random.nextInt(9)).toDouble();
  final double peak = _round2(duration * 0.4);
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.settle,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleX,
        peak,
        duration,
        _band(random, (1.08, 1.22), 2),
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleY,
        peak,
        duration,
        _band(random, (0.82, 0.94), 2),
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleZ,
        peak,
        duration,
        _band(random, (1.08, 1.22), 2),
      ),
    ],
  );
}

GlossRealDropAnimationClip _enterFluidClip(math.Random random) {
  final double duration = (14 + random.nextInt(9)).toDouble();
  final double peak = _round2(duration * 0.4);
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.enterFluid,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(peak, _band(random, (0.18, 0.38), 2)),
          _key(duration, 0, easing: GlossRealDropAnimationEasing.easeOut),
        ],
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleX,
        peak,
        duration,
        _band(random, (1.16, 1.35), 2),
      ),
      _pulseScaleTrack(
        GlossRealDropAnimationTarget.scaleZ,
        peak,
        duration,
        _band(random, (1.16, 1.35), 2),
      ),
    ],
  );
}

GlossRealDropAnimationClip _submergedClip(math.Random random) {
  final double duration = (28 + random.nextInt(17)).toDouble();
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.submerged,
    durationTicks: duration,
    loop: true,
    tracks: <GlossRealDropAnimationTrack>[
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, 0),
          _key(duration / 2, _band(random, (0.1, 0.24), 2)),
          _key(duration, 0),
        ],
      ),
      _track(
        GlossRealDropAnimationTarget.rotationY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[_key(0, 0), _key(duration, 360)],
      ),
    ],
  );
}

GlossRealDropAnimationClip _exitFluidClip(math.Random random) {
  final double duration = (10 + random.nextInt(7)).toDouble();
  return GlossRealDropAnimationClip(
    trigger: GlossRealDropAnimationTrigger.exitFluid,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      _track(
        GlossRealDropAnimationTarget.offsetY,
        GlossRealDropAnimationBlend.add,
        <GlossRealDropAnimationKeyframe>[
          _key(0, _band(random, (0.16, 0.32), 2)),
          _key(duration, 0, easing: GlossRealDropAnimationEasing.easeOut),
        ],
      ),
    ],
  );
}

GlossRealDropAnimationClip _materialPulseClip(
  GlossRealDropAnimationTrigger trigger,
  String materialMap,
  math.Random random,
) {
  final double duration = (12 + random.nextInt(9)).toDouble();
  final double peak = _round2(duration * 0.3);
  final double hold = _round2(duration * 0.62);
  return GlossRealDropAnimationClip(
    trigger: trigger,
    durationTicks: duration,
    tracks: <GlossRealDropAnimationTrack>[
      for (final GlossRealDropAnimationTarget target
          in const <GlossRealDropAnimationTarget>[
            GlossRealDropAnimationTarget.glow,
            GlossRealDropAnimationTarget.lightLevel,
          ])
        _track(
          target,
          GlossRealDropAnimationBlend.replace,
          <GlossRealDropAnimationKeyframe>[
            _key(0, 0),
            _key(
              peak,
              0,
              materialMap: materialMap,
              easing: GlossRealDropAnimationEasing.easeOut,
            ),
            _key(
              hold,
              0,
              materialMap: materialMap,
              easing: GlossRealDropAnimationEasing.hold,
            ),
            _key(duration, 0, easing: GlossRealDropAnimationEasing.easeOut),
          ],
        ),
    ],
  );
}

GlossRealDropAnimationTrack _pulseScaleTrack(
  GlossRealDropAnimationTarget target,
  double peak,
  double duration,
  double value,
) => _track(
  target,
  GlossRealDropAnimationBlend.multiply,
  <GlossRealDropAnimationKeyframe>[
    _key(0, 1),
    _key(peak, value, easing: GlossRealDropAnimationEasing.backOut),
    _key(duration, 1, easing: GlossRealDropAnimationEasing.easeOut),
  ],
);

GlossRealDropAnimationTrack _track(
  GlossRealDropAnimationTarget target,
  GlossRealDropAnimationBlend blend,
  List<GlossRealDropAnimationKeyframe> keyframes,
) => GlossRealDropAnimationTrack(
  target: target,
  blend: blend,
  keyframes: keyframes,
);

GlossRealDropAnimationKeyframe _key(
  double tick,
  double value, {
  String materialMap = '',
  GlossRealDropAnimationEasing easing = GlossRealDropAnimationEasing.linear,
}) => GlossRealDropAnimationKeyframe(
  tick: tick,
  value: value,
  materialMap: materialMap,
  easing: easing,
);
