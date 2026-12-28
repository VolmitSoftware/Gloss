part of '../showcase_randomizer.dart';

GlossScoreboardDoc buildRandomScoreboardShowcase(
  GlossScoreboardDoc current,
  math.Random random,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final String server = showcasePick(random, showcaseServerNames);
  final String rank = showcasePick(random, showcaseRanks);
  final List<String> lines = <String>[
    '&7Player &f{{ player.name }}',
    "&7Rank {{ papi('vault_prefix', '${mood.legacy}$rank') }}",
    '',
    "&7Ping {{ player.ping < 80 ? '&a' : "
        "player.ping < 160 ? '&e' : '&c' }}{{ player.ping }}ms",
    "&7Health &a{{ bar(player.health, 20, 8, '■', '□') }}",
    '&7Online &a{{ server.online }}&8/&a{{ server.maxPlayers }}',
    '&7TPS &a{{ fixed(server.tps, 1) }}',
    "&7Tick &f{{ fixed(metric('react.tick-ms', 1000 / server.tps), 1) }}ms",
    '',
    '${showcaseTickPrefix(random, mood, framesPerSecond: 1.0).text}&l'
        '${showcasePick(random, showcaseStatusWords)}',
    '&7${showcaseAlignment(random, showcasePick(random, showcaseEvents)).text}',
    showcaseBoardEasterEgg(random),
    '&8${showcasePick(random, showcaseDomains)}',
  ];
  if (random.nextBool()) {
    lines.insert(
      8,
      "&7Balance &6\$"
      "{{ fixed(papiNumber('vault_eco_balance', 0), 2) }}",
    );
  }
  final String titlePrefix = showcasePick(random, <String>[
    '${mood.legacy}&l',
    '${mood.legacy}&o',
    '&f&l',
    '&7&n',
  ]);
  return GlossScoreboardDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    select: GlossScoreboardSelect(
      priority: random.nextInt(31),
      when: showcasePick(random, <String>[
        'true',
        "viewer.world == 'world'",
        "hasPermission('viewer', 'gloss.board.vip')",
        "inGroup('viewer', 'vip')",
      ]),
    ),
    presentation: GlossScoreboardPresentation(
      title: '$titlePrefix${server.toUpperCase()}',
      lines: glossScoreboardLines(lines),
      hideNumbers: random.nextInt(4) != 0,
    ),
    variants: <GlossScoreboardVariant>[
      GlossScoreboardVariant(
        id: 'critical-health',
        priority: 100,
        when: 'viewer.healthPercent <= 25',
        presentation: GlossScoreboardPresentation(
          title: '&c&lLOW HEALTH',
          lines: glossScoreboardLines(<String>[
            '&cYou are in danger',
            '&7Health &f{{ fixed(player.health, 1) }}',
            '&7Find somewhere safe',
          ]),
          hideNumbers: true,
        ),
      ),
      for (int index = 0; index < 1 + random.nextInt(4); index++)
        GlossScoreboardVariant(
          id: 'context-$index',
          priority: 20 + index * 10,
          when: showcasePick(random, <String>[
            'viewer.ping >= 120',
            "viewer.world == 'world_nether'",
            "hasPermission('viewer', 'gloss.board.staff')",
            'server.online >= 20',
          ]),
          presentation: GlossScoreboardPresentation(
            title: '${mood.legacy}${showcasePick(random, showcaseStatusWords)}',
            lines: glossScoreboardLines(<String>[
              '&f{{ player.name }}',
              '&7${showcasePick(random, showcaseEvents)}',
              for (final String line in (List<String>.of(
                lines,
              )..shuffle(random)).take(3 + random.nextInt(7)))
                line,
            ]),
            hideNumbers: random.nextBool(),
          ),
        ),
    ],
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

GlossMotdDoc buildRandomMotdShowcase(GlossMotdDoc current, math.Random random) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final int count = 3 + random.nextInt(4);
  final String server = showcasePick(random, showcaseServerNames);
  final int easterIndex = random.nextInt(count);
  final List<GlossMotdEntry> entries = <GlossMotdEntry>[];
  for (int index = 0; index < count; index++) {
    final List<String> lines = <String>[
      '${showcaseColorEffect(random, mood).text}&l$server &8• &7'
          '${showcasePick(random, showcaseEvents)}',
    ];
    if (index != count - 1) {
      lines.add(
        index == easterIndex
            ? showcaseEasterEgg(random)
            : index.isEven
            ? '&8${showcaseAlignment(random, showcasePick(random, showcaseHeadlines)).text}'
            : "&7Online &a{{ server.online }}&8/&a{{ server.maxPlayers }} "
                  '&8• &7${showcasePick(random, showcaseDomains)}',
      );
    }
    entries.add(
      GlossMotdEntry(
        lines: lines,
        sample: _motdSample(random, index == 0),
        online: random.nextBool() ? '{{ server.online }}' : null,
        max: random.nextInt(3) == 0 ? '${64 + random.nextInt(4) * 64}' : null,
        version: random.nextInt(3) == 0
            ? '${showcaseColorEffect(random, mood).text}'
                  '${showcasePick(random, showcaseStatusWords)}'
            : null,
      ),
    );
  }
  return GlossMotdDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    entries: entries,
    links: _motdLinks(random, mood),
  )..extras['show'] = showcaseShow(random, viewerAware: false);
}

/// The hover list under the player count: the worlds a server runs, read as a
/// list because that is what the vanilla list it replaces looks like. The
/// first entry always carries one, so a generated document always teaches the
/// field; `MotdDoc.MAX_SAMPLE_LINES` caps it well above what is generated.
List<String> _motdSample(math.Random random, bool always) {
  if (!always && random.nextInt(3) != 0) return <String>[];
  final List<String> worlds = List<String>.of(showcaseWorlds)..shuffle(random);
  return <String>[
    '&8Now open',
    for (final String world in worlds.take(2 + random.nextInt(4)))
      '&7 • &f$world',
  ];
}

/// Pause-menu links: one client-labelled entry per kind the pool offers, plus
/// an authored label often enough to teach that both forms exist. Every url is
/// an https address with a host, because anything else refuses the file.
List<GlossMotdLink> _motdLinks(math.Random random, ShowcaseMood mood) {
  if (random.nextInt(4) == 0) return <GlossMotdLink>[];
  final List<String> domains = List<String>.of(showcaseDomains)
    ..shuffle(random);
  final List<String> types = List<String>.of(glossMotdLinkTypes)
    ..shuffle(random);
  final int count = 1 + random.nextInt(3);
  final List<GlossMotdLink> links = <GlossMotdLink>[
    for (int index = 0; index < count; index++)
      GlossMotdLink(
        type: types[index],
        url: 'https://${domains[index % domains.length]}',
      ),
  ];
  if (random.nextBool()) {
    links.add(
      GlossMotdLink(
        label:
            '${showcaseColorEffect(random, mood).text}'
            '${showcasePick(random, showcaseStatusWords)}',
        url: 'https://${domains[count % domains.length]}/news',
      ),
    );
  }
  return links;
}

/// A join and a leave line in one mood, each with a staff variant often
/// enough to teach that variants are per reader. Both blocks are always
/// present: an absent block is a silent document, which reads as a bug in a
/// randomized sample rather than as a feature.
GlossConnectionsDoc buildRandomConnectionsShowcase(
  GlossConnectionsDoc current,
  math.Random random,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final String server = showcasePick(random, showcaseServerNames);
  GlossConnectionsSection build(String glyph, String verb, bool counts) {
    final String accent = showcaseColorEffect(random, mood).text;
    return GlossConnectionsSection(
      audience: random.nextInt(4) == 0
          ? glossConnectionsAudienceServer
          : glossConnectionsAudienceNetwork,
      presentation: GlossConnectionsPresentation(
        text: counts
            ? '$accent$glyph &f{{ subject.name }} &7$verb &8• &7'
                  '{{ server.online }}&8/&7{{ server.maxPlayers }}'
            : '$accent$glyph &f{{ subject.name }} &7$verb',
      ),
      variants: <GlossConnectionsVariant>[
        if (random.nextBool())
          GlossConnectionsVariant(
            priority: 10,
            when: "inGroup('subject', 'staff')",
            presentation: GlossConnectionsPresentation(
              text:
                  '$accent$glyph &e&l{{ subject.name }} &7$verb &8• &7'
                  '$server staff',
            ),
          ),
      ],
    )..extras['show'] = showcaseShow(random, viewerAware: true);
  }

  return GlossConnectionsDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    join: build('+', showcasePick(random, _connectionsJoinVerbs), true),
    leave: build('-', showcasePick(random, _connectionsLeaveVerbs), false),
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

const List<String> _connectionsJoinVerbs = <String>[
  'joined',
  'is here',
  'walked in',
  'came online',
];

const List<String> _connectionsLeaveVerbs = <String>[
  'left',
  'logged off',
  'headed out',
  'went dark',
];

/// One complete HUD line in one mood, on one of the three client surfaces,
/// always with the condition that actually selects it. A randomized surface
/// that kept the shipped `select.when` of false would render an empty stage,
/// which reads as a broken sample rather than as a document.
GlossSurfaceDoc buildRandomSurfaceShowcase(
  GlossSurfaceDoc current,
  math.Random random,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final String kind = showcasePick(random, glossSurfaceKinds);
  final String accent = showcaseColorEffect(random, mood).text;
  final String server = showcasePick(random, showcaseServerNames);
  final List<String> slots = kind == glossSurfaceKindActionbar
      ? showcasePick(random, const <List<String>>[
          <String>['center'],
          <String>['left'],
          <String>['right'],
          <String>['left', 'right'],
        ])
      : const <String>['center'];

  GlossSurfacePresentation present({required bool alternate}) => switch (kind) {
    glossSurfaceKindBossbar => GlossSurfacePresentation(
      title: alternate
          ? '$accent&l${server.toUpperCase()} &8┃ &fpush'
          : '$accent&l${server.toUpperCase()} &8┃ '
                '&f{{ viewer.name }}',
      progress: showcasePick(random, const <String>[
        '{{ clamp(viewer.health / viewer.maxHealth, 0, 1) }}',
        '{{ clamp(server.online / server.maxPlayers, 0, 1) }}',
        '{{ clamp(viewer.level / 30, 0, 1) }}',
      ]),
      color: showcasePick(random, glossSurfaceColors),
      style: showcasePick(random, glossSurfaceStyles),
      slots: slots,
      priority: alternate ? 'modal' : 'progress',
      ttlTicks: 40 + random.nextInt(400),
    ),
    glossSurfaceKindTitle => GlossSurfacePresentation(
      title: alternate
          ? '&c&lWATCH YOUR STEP'
          : '$accent&l${server.toUpperCase()}',
      subtitle: alternate
          ? '&7{{ viewer.world }}'
          : '&7{{ viewer.name }} &8· &7level &f{{ viewer.level }}',
      slots: slots,
      priority: alternate ? 'modal' : 'notice',
      fadeInTicks: 4 + random.nextInt(20),
      stayTicks: 30 + random.nextInt(90),
      fadeOutTicks: 4 + random.nextInt(20),
      trigger: showcasePick(random, glossSurfaceTriggers),
      repeatTicks: 100 + random.nextInt(600),
      ttlTicks: 60 + random.nextInt(300),
    ),
    _ => GlossSurfacePresentation(
      text: alternate
          ? '&c&l! &fLOW HEALTH &8┃ '
                '&c{{ fixed(viewer.health, 1) }}'
          : '$accent┃ &7tps &f{{ fixed(server.tps, 1) }} '
                '&8┃ &7online &f{{ server.online }}&8/&7'
                '{{ server.maxPlayers }}',
      slots: slots,
      priority: alternate ? 'modal' : 'status',
      ttlTicks: 20 + random.nextInt(200),
    ),
  };

  return GlossSurfaceDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    surface: kind,
    select: GlossSurfaceSelect(
      priority: random.nextInt(40),
      when: showcasePick(random, const <String>[
        'viewer.health > 0',
        "viewer.world != 'hidden_world'",
        'server.online >= 0',
        "inGroup('viewer', 'default')",
      ]),
    ),
    presentation: present(alternate: false),
    variants: <GlossSurfaceVariant>[
      if (random.nextBool())
        GlossSurfaceVariant(
          id: 'critical',
          priority: 40,
          when: 'viewer.healthPercent <= 25',
          presentation: present(alternate: true),
        ),
    ],
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

GlossEmojiDoc buildRandomEmojiShowcase(
  GlossEmojiDoc current,
  math.Random random,
) {
  final (String, String) choice = showcasePick(random, _emojiChoices);
  final int shape = random.nextInt(3);
  final String emoji = switch (shape) {
    0 => choice.$2,
    1 => glossParseUnicodeText(choice.$2),
    _ => showcasePick(random, _emojiCompounds),
  };
  return GlossEmojiDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    trigger: random.nextInt(5) == 0 ? '' : choice.$1,
    emoji: emoji,
    enabled: random.nextInt(5) != 0,
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

/// Chat shorthands a town like this one would actually register.
const List<(String, String)> _emojiChoices = <(String, String)>[
  ('<3', 'U+2764;'),
  (':)', 'U+1F60A;'),
  ('*', 'U+2728;'),
  ('gg', 'U+1F3C6;'),
  (':coffee:', 'U+2615;'),
  (':pie:', 'U+1F967;'),
  (':cherry:', 'U+1F352;'),
  (':owl:', 'U+1F989;'),
  (':log:', 'U+1FAB5;'),
  (':fire:', 'U+1F525;'),
  (':ring:', 'U+1F48D;'),
  (':curtain:', 'U+1F3AD;'),
  (':pine:', 'U+1F332;'),
  (':moon:', 'U+1F319;'),
  (':record:', 'U+1F4BF;'),
  (':phone:', 'U+260E;'),
  (':key:', 'U+1F511;'),
  (':donut:', 'U+1F369;'),
  (':fish:', 'U+1F41F;'),
  (':star:', 'U+2B50;'),
];

const List<String> _emojiCompounds = <String>[
  'U+1F3F3;U+FE0F;U+200D;U+1F308;',
  'U+1F441;U+FE0F;U+200D;U+1F5E8;U+FE0F;',
  'U+2601;U+FE0F;U+200D;U+1F525;',
  'U+1F43F;U+FE0F;U+200D;U+2B1B;',
];

GlossBubbleStyleDoc buildRandomBubbleShowcase(
  GlossBubbleStyleDoc current,
  math.Random random,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final int selectShape = random.nextInt(4);
  return GlossBubbleStyleDoc(
    schemaVersion: current.schemaVersion,
    revision: current.revision,
    prefix: random.nextBool()
        ? '${showcaseRichText(random, mood, showcasePick(random, mood.glyphs))} '
              '${showcaseColorEffect(random, mood).text}'
              '${showcasePick(random, _formatCodes)}'
        : '${showcaseRichText(random, mood, showcasePick(random, mood.glyphs))} '
              '${showcaseColorEffect(random, mood).text}'
              '${showcaseAlignment(random, showcasePick(random, mood.glyphs)).text}',
    offsetRaw: <num>[
      _round((random.nextDouble() - 0.5) * 1.2),
      _round(1.2 + random.nextDouble() * 1.4),
      _round((random.nextDouble() - 0.5) * 0.8),
    ],
    wordWrapChars: 36 + random.nextInt(73),
    maxAliveMs: 4000 + ((random.nextInt(8001) + 4000) % 8001),
    motion: _randomBubbleMotion(random),
    shimmer: _randomBubbleShimmer(random, mood),
    followPlayer: random.nextBool(),
    hideOwn: random.nextBool(),
    style: showcaseDisplayStyle(random, mood),
    box: showcaseBox(random, mood),
    particleLayers: showcaseParticleLayers(
      random,
      mood,
      scopes: <String>['projection', 'text', 'line', 'span', 'local'],
    ),
    select: switch (selectShape) {
      0 => null,
      1 => GlossBubbleSelect(
        priority: 10 + random.nextInt(41),
        when: "matchesGlob(viewer.world, 'world*')",
      ),
      2 => GlossBubbleSelect(
        priority: 10 + random.nextInt(41),
        when: "oneOf(viewer.gameMode, ['SURVIVAL', 'ADVENTURE']) && viewer.healthPercent <= 50",
      ),
      _ => GlossBubbleSelect(
        priority: 10 + random.nextInt(41),
        when: "matchesGlob(viewer.world, 'world*') && inGroup('viewer', 'vip')",
      ),
    },
  )..extras['show'] = showcaseShow(random, viewerAware: true);
}

GlossBubbleShimmer _randomBubbleShimmer(math.Random random, ShowcaseMood mood) {
  final int durationMs = 450 + random.nextInt(1051);
  final int passShape = (random.nextInt(4) + 1) % 4;
  return GlossBubbleShimmer(
    spawn: passShape != 1,
    flyAway: passShape != 2,
    color: showcasePick(random, <String>[
      '#ffffff',
      mood.primary.toLowerCase(),
      mood.secondary.toLowerCase(),
    ]),
    width: 2 + random.nextInt(6),
    durationMs: durationMs,
    spawnDelayMs: random.nextInt(251),
    flyAwayLeadMs: durationMs + random.nextInt(501),
  );
}

GlossBubbleMotion _randomBubbleMotion(math.Random random) {
  final double travel = _round(0.25 + random.nextDouble() * 0.95);
  final double lift = _round(0.4 + random.nextDouble() * 1.2);
  final double fall = _round(0.2 + random.nextDouble());
  final double spin = _round(10 + random.nextDouble() * 110);
  final double shrink = _round(0.2 + random.nextDouble() * 0.35);
  final int mode = random.nextInt(4);
  return switch (mode) {
    0 => GlossBubbleMotion(
      translation: GlossBubbleMotionVector(
        x: '$travel * t',
        y: '$lift * sin(pi * t) - $fall * t',
        z: '${_round(travel / 2)} * sin(pi * 2 * t + seed * pi)',
      ),
      scale: GlossBubbleMotionVector(
        x: '1 - $shrink * smoothstep(0.5, 1, t)',
        y: '1 - $shrink * smoothstep(0.5, 1, t)',
        z: '1 - $shrink * smoothstep(0.5, 1, t)',
      ),
      rotation: GlossBubbleMotionVector(
        x: '${_round(spin / 4)} * t',
        y: '${_round(spin / 2)} * t',
        z: '$spin * t',
      ),
      opacity: '1 - smoothstep(0.72, 1, t)',
    ),
    1 => GlossBubbleMotion(
      translation: GlossBubbleMotionVector(
        x: '0.12 * (lineCount - 1) * sin(pi * 2 * t + seed * pi)',
        y: '$lift * smoothstep(0, 1, t)',
        z: '${_round(travel / 3)} * sin(pi * t)',
      ),
      scale: GlossBubbleMotionVector.scaleDefaults(),
      rotation: GlossBubbleMotionVector(
        x: '0',
        y: '${_round(spin / 3)} * t',
        z: '${_round(spin / 8)} * sin(pi * 2 * t)',
      ),
      opacity: '1 - smoothstep(0.6, 1, t)',
    ),
    2 => GlossBubbleMotion(
      translation: GlossBubbleMotionVector(
        x: '${_round(travel / 2)} * sin(pi * 2 * t + seed * pi * 2)',
        y: '${_round(lift / 2)} * t + 0.08 * stackY',
        z: '${_round(travel / 2)} * cos(pi * 2 * t + seed * pi * 2)',
      ),
      scale: GlossBubbleMotionVector(
        x: '1 - $shrink * smoothstep(0.35, 1, t)',
        y: '1 - $shrink * smoothstep(0.35, 1, t)',
        z: '1 - $shrink * smoothstep(0.35, 1, t)',
      ),
      rotation: GlossBubbleMotionVector(
        x: '$spin * t',
        y: '${_round(spin / 2)} * t',
        z: '${_round(0 - spin)} * t',
      ),
      opacity: '1',
    ),
    _ => GlossBubbleMotion(
      translation: GlossBubbleMotionVector(
        x: '$travel * (t - smoothstep(0.55, 1, t))',
        y: '$lift * sin(pi * t) - $fall * pow(t, 3)',
        z: '${_round(travel / 4)} * sin(pi * 4 * t + stackIndex)',
      ),
      scale: GlossBubbleMotionVector(
        x: '1 + 0.18 * sin(pi * 4 * t)',
        y: '1 - 0.25 * t',
        z: '1 + 0.18 * cos(pi * 4 * t)',
      ),
      rotation: GlossBubbleMotionVector(
        x: '${_round(spin / 5)} * sin(pi * 2 * t)',
        y: '$spin * t',
        z: '${_round(spin / 3)} * t',
      ),
      opacity: 'smoothstep(0, 0.08, t) * (1 - smoothstep(0.82, 1, t))',
    ),
  };
}
