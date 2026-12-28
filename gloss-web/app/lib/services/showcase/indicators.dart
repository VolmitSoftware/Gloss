part of '../showcase_randomizer.dart';

GlossDamageIndicatorsDoc buildRandomDamageIndicatorsShowcase(
  GlossDamageIndicatorsDoc current,
  math.Random random,
) {
  return GlossDamageIndicatorsDoc(
    schemaVersion: glossDamageIndicatorsCurrentSchemaVersion,
    revision: current.revision,
    limits: GlossDamageIndicatorLimits(
      maxPerSecond: 16 + random.nextInt(105),
      lifetimeMs: 750 + random.nextInt(76) * 50,
      minimumDelta: showcasePick(random, const <double>[
        0,
        0.001,
        0.005,
        0.01,
        0.05,
        0.1,
        0.25,
        0.5,
        1,
      ]),
      decimals: random.nextInt(5),
    ),
    damage: _randomDamageIndicatorStyle(random, healing: false),
    healing: _randomDamageIndicatorStyle(random, healing: true),
    audience: GlossDamageIndicatorAudience(
      when: showcasePick(random, <String>[
        'true',
        "viewer.world == 'world'",
        "viewer.world != '${showcasePick(random, const <String>['world_nether', 'world_the_end'])}'",
        "hasPermission('viewer', 'gloss.indicators.show')",
      ]),
    ),
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

GlossDamageIndicatorStyle _randomDamageIndicatorStyle(
  math.Random random, {
  required bool healing,
}) {
  final double startScale = _band(random, (0.65, 1.8), 2);
  final double endScaleFactor = _band(random, (0.62, 1.38), 2);
  final GlossDamageIndicatorPresentation presentation =
      GlossDamageIndicatorPresentation(
        format: showcasePick(
          random,
          healing
              ? const <String>[
                  '&a&lRESTORED',
                  '&a&l+{amount}',
                  '&2&l{amount}',
                  '&b+{amount} &aHP',
                  '&a[{amount}]',
                  '&e&l+{amount}',
                  '&f{amount} &aHEAL',
                  '&a{{ align(\'{amount}\', 8, \'center\') }}',
                  '&e{{ align(\'{amount}\', 8, \'right\') }}',
                ]
              : const <String>[
                  '&c&lOUCH!',
                  '&c&l{amount}',
                  '&4&l-{amount}',
                  '&6{amount} &cDMG',
                  '&c[{amount}]',
                  '&5&l{amount}&d!',
                  '&e-{amount} &6HP',
                  '&c{{ align(\'{amount}\', 8, \'center\') }}',
                  '&6{{ align(\'{amount}\', 8, \'right\') }}',
                ],
        ),
        offset: Vec3(
          _band(random, (-0.45, 0.45), 2),
          _band(random, healing ? (-0.25, 0.9) : (0.35, 1.4), 2),
          _band(random, (-0.45, 0.45), 2),
        ),
        motion: GlossDamageIndicatorMotion(
          horizontalSpeed: _band(
            random,
            healing ? (0.15, 1.8) : (0.35, 2.4),
            2,
          ),
          verticalSpeed: _band(random, healing ? (0.25, 2.4) : (0.7, 3.4), 2),
          verticalAcceleration: _band(
            random,
            healing ? (-1.5, 1.0) : (-4.0, -0.25),
            2,
          ),
          spinDegreesPerSecond: _band(random, (-360, 360), 0),
        ),
        transform: GlossDamageIndicatorTransform(
          startScale: startScale,
          endScale: _round2(startScale * endScaleFactor),
          fadeStartFraction: _band(random, (0.42, 0.86), 2),
        ),
      );
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  presentation.format = showcaseRichText(random, mood, presentation.format);
  presentation.style = showcaseDisplayStyle(random, mood);
  presentation.box = showcaseBox(random, mood);
  presentation.particleLayers = showcaseParticleLayers(
    random,
    mood,
    scopes: <String>['projection', 'text', 'line', 'span', 'local'],
  );
  return GlossDamageIndicatorStyle(
    when: healing ? 'event.healing' : 'event.damage',
    presentation: presentation,
    variants: <GlossDamageIndicatorVariant>[
      for (int index = 0; index < 1 + random.nextInt(4); index++)
        GlossDamageIndicatorVariant(
          id: 'context-$index',
          priority: 10 + index * 10,
          when: showcasePick(random, <String>[
            'event.amount < 2',
            'event.amount >= 12',
            "viewer.world == 'world_nether'",
            'viewer.healthPercent < 40',
          ]),
          presentation: _randomDamageIndicatorVariantPresentation(
            presentation,
            random,
            healing: healing,
          ),
        ),
      GlossDamageIndicatorVariant(
        id: healing ? 'large-heal' : 'critical-hit',
        priority: healing ? 60 : 100,
        when: healing
            ? 'event.amount >= 8'
            : 'event.criticalKnown && event.critical',
        presentation: _randomDamageIndicatorVariantPresentation(
          presentation,
          random,
          healing: healing,
          critical: true,
        ),
      ),
    ],
  );
}

GlossDamageIndicatorPresentation _randomDamageIndicatorVariantPresentation(
  GlossDamageIndicatorPresentation base,
  math.Random random, {
  required bool healing,
  bool critical = false,
}) {
  final GlossDamageIndicatorPresentation presentation = base.copy();
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  presentation.style = showcaseDisplayStyle(random, mood);
  presentation.box = showcaseBox(random, mood);
  presentation.particleLayers = showcaseParticleLayers(
    random,
    mood,
    scopes: <String>['projection', 'text', 'line', 'span', 'local'],
  );
  presentation.format = healing
      ? showcasePick(random, const <String>[
          '&a&l+{amount} &2BURST',
          '&b&l+{amount} &3HEAL',
          '&f&l{amount} &aRESTORED',
        ])
      : critical
      ? showcasePick(random, const <String>[
          '&6&lCRIT &e-{amount}',
          '&e&l-{amount} &6CRITICAL',
          '&f&l{amount} &6CRIT',
        ])
      : showcasePick(random, const <String>[
          '&c&l-{amount} &4HIT',
          '&e-{amount}',
          '&6&l{amount} &cDAMAGE',
        ]);
  presentation.format = showcaseRichText(random, mood, presentation.format);
  presentation.offset.y = _round2(base.offset.y + 0.12);
  presentation.motion.horizontalSpeed = _round2(
    math.min(3.2, base.motion.horizontalSpeed * 1.2),
  );
  presentation.motion.verticalSpeed = _round2(
    math.min(4.0, base.motion.verticalSpeed * 1.15),
  );
  presentation.motion.spinDegreesPerSecond = showcasePick(
    random,
    const <double>[-360, -240, 240, 360],
  );
  presentation.transform.startScale = _round2(
    math.min(2.4, base.transform.startScale * 1.25),
  );
  presentation.transform.endScale = _round2(
    math.min(2.8, base.transform.endScale * 1.15),
  );
  presentation.transform.fadeStartFraction = math.max(
    0.5,
    base.transform.fadeStartFraction,
  );
  return presentation;
}
