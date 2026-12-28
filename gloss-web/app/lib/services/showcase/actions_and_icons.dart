part of '../showcase_randomizer.dart';

HuiButtonData _randomButtonData(
  EditorStore store,
  math.Random random, {
  required Vec3 componentOffset,
}) {
  final HuiButtonData data = _buttonDataForRecipe(
    store,
    random,
    random.nextInt(6),
    componentOffset,
  );
  data.icon = _randomIcon(store, random);
  return data;
}

HuiButtonData _buttonDataForRecipe(
  EditorStore store,
  math.Random random,
  int recipe,
  Vec3 componentOffset,
) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final bool menuAnchored = random.nextBool();
  final Vec3 hitboxOffset = menuAnchored
      ? Vec3(componentOffset.x, componentOffset.y, componentOffset.z + 0.02)
      : Vec3(0, 0, 0.02);
  final String trigger = showcasePick(random, huiActionTriggers);
  final String alternateTrigger = trigger == 'right_click'
      ? 'shift_right_click'
      : 'right_click';
  final List<HuiAction> actions = switch (recipe % 6) {
    0 => <HuiAction>[
      _randomSoundAction(store, random, trigger),
      random.nextBool()
          ? HuiCommandAction('/spawn', 'player', trigger)
          : HuiCommandAction('time query daytime', 'server', trigger),
    ],
    1 => <HuiAction>[
      _randomSoundAction(store, random, trigger),
      HuiTeleportAction(
        showcasePick(random, <String>[
          'minecraft:overworld',
          'minecraft:the_nether',
          'minecraft:the_end',
        ]),
        (random.nextInt(401) - 200).toDouble(),
        (64 + random.nextInt(48)).toDouble(),
        (random.nextInt(401) - 200).toDouble(),
        (random.nextInt(361) - 180).toDouble(),
        (random.nextInt(121) - 60).toDouble(),
        trigger,
      ),
    ],
    2 => <HuiAction>[
      HuiMessageAction(
        '<gradient:${mood.primary}:${mood.secondary}>'
        '${showcasePick(random, showcaseHeadlines)}</gradient>',
        trigger,
      ),
      HuiConnectAction(
        showcasePick(random, <String>[
          'lobby',
          'survival-1',
          'events',
          'creative',
        ]),
        trigger,
      ),
    ],
    3 => <HuiAction>[
      HuiMessageAction(
        '<gray>${showcasePick(random, showcaseEvents)}</gray>',
        trigger,
      ),
      _randomNavigationAction(store, random, trigger),
    ],
    4 => <HuiAction>[
      _randomSoundAction(store, random, trigger),
      HuiMessageAction(
        '<${mood.primary}>${showcasePick(random, showcaseStatusWords)}</${mood.primary}>',
        trigger,
      ),
      HuiCommandAction('/help', 'player', alternateTrigger),
    ],
    _ => <HuiAction>[
      HuiMessageAction(
        '<white>${showcasePick(random, showcaseHeadlines)}</white>',
        trigger,
      ),
      _randomSoundAction(store, random, alternateTrigger),
      _randomNavigationAction(store, random, trigger),
    ],
  };
  final List<String> iconTypes = <String>[
    'item',
    'block',
    'text',
    'playerHead',
    'entity',
    ..._availableAssetIconTypes(store),
  ];
  return HuiButtonData(
    0.04 + random.nextDouble() * 0.16,
    actions,
    _randomIcon(
      store,
      random,
      preferredType: iconTypes[recipe % iconTypes.length],
    ),
    random.nextInt(4) != 0
        ? HuiHitbox(
            0.45 + random.nextDouble() * 0.1,
            0.18 + random.nextDouble() * 0.08,
            hitboxOffset,
            menuAnchored ? HuiHitboxAnchor.menu : HuiHitboxAnchor.button,
          )
        : null,
    random.nextInt(11),
    _randomHoverEasing(random),
  );
}

HuiSoundAction _randomSoundAction(
  EditorStore store,
  math.Random random,
  String trigger,
) => HuiSoundAction(
  _sound(store, random),
  showcasePick(random, huiSoundSources),
  _round2(0.55 + random.nextDouble() * 1.25),
  _round2(0.55 + random.nextDouble() * 1.4),
  trigger,
);

HuiNavigateAction _randomNavigationAction(
  EditorStore store,
  math.Random random,
  String trigger,
) {
  final List<String> targets = <String>[
    for (final WorkspaceDoc document in store.workspace.docs)
      if (DocumentTypeRegistry.of(document.kind) is MenuDocumentType &&
          document.runtimeId != null &&
          document.id != store.workspace.activeId)
        document.runtimeId!,
  ];
  if (targets.isNotEmpty && random.nextBool()) {
    return HuiNavigateAction(
      showcasePick(random, targets),
      random.nextBool() ? 'push' : 'replace',
      trigger,
    );
  }
  if (random.nextInt(4) == 0) {
    // Page mode pages the surface already open, so its target is a pager
    // token, not a menu id.
    return HuiNavigateAction(
      showcasePick(random, <String>['next', 'prev']),
      'page',
      trigger,
    );
  }
  return HuiNavigateAction(
    '',
    showcasePick(random, <String>['back', 'home', 'close']),
    trigger,
  );
}

HuiToggleData _randomToggleData(EditorStore store, math.Random random) {
  final (String, String) labels = showcasePick(random, _toggleLabels);
  final (String, String) condition = showcasePick(random, <(String, String)>[
    ('%player_is_op%', 'yes'),
    ('%player_world%', 'world'),
    ('%player_has_permission_gloss.vip%', 'true'),
  ]);
  final String trigger = showcasePick(random, huiActionTriggers);
  final HuiIcon trueIcon = _randomIcon(store, random);
  final HuiIcon falseIcon = _randomIcon(store, random);
  return HuiToggleData(
    0.05 + random.nextDouble() * 0.1,
    condition.$1,
    condition.$2,
    <HuiAction>[
      HuiMessageAction('<green>${labels.$1}</green>', trigger),
      _randomSoundAction(store, random, trigger),
    ],
    <HuiAction>[
      HuiMessageAction('<red>${labels.$2}</red>', trigger),
      _randomSoundAction(store, random, trigger),
    ],
    trueIcon,
    falseIcon,
    HuiHitbox(
      0.45 + random.nextDouble() * 0.1,
      0.18 + random.nextDouble() * 0.08,
      Vec3(0, 0, random.nextDouble() * 0.06),
      HuiHitboxAnchor.button,
    ),
    random.nextInt(11),
    _randomHoverEasing(random),
  );
}

const List<(String, String)> _toggleLabels = <(String, String)>[
  ('Lodge lights', 'Lodge dark'),
  ('Coffee on', 'Coffee off'),
  ('Owls watching', 'Owls asleep'),
  ('Curtains open', 'Curtains shut'),
  ('Radio on', 'Radio off'),
  ('Tools', 'Tools'),
];

HuiHoverEasing _randomHoverEasing(math.Random random) =>
    HuiHoverEasing.values[random.nextInt(HuiHoverEasing.values.length)];

HuiIcon _randomIcon(
  EditorStore store,
  math.Random random, {
  String? preferredType,
}) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final List<String> availableTypes = <String>[
    'text',
    'item',
    'block',
    'entity',
    'playerHead',
    ..._availableAssetIconTypes(store),
  ];
  final String selected =
      preferredType != null && availableTypes.contains(preferredType)
      ? preferredType
      : showcasePick(random, availableTypes);
  return _randomIconOfType(store, random, mood, selected);
}

List<String> _availableAssetIconTypes(EditorStore store) => <String>[
  if ((store.images?.paths.length ?? 0) >= 1) 'textImage',
  if ((store.images?.paths.length ?? 0) >= 2) 'animatedTextImage',
  if (store.catalogs.customItems.isNotEmpty) 'customItem',
];

List<HuiIcon> _availableAssetIcons(
  EditorStore store,
  math.Random random,
  ShowcaseMood mood,
) {
  final List<String> images = store.images?.paths.toList() ?? <String>[];
  images.sort();
  final List<CustomItemEntry> customItems = store.catalogs.customItems.items;
  final CustomItemEntry? customItem = customItems.isEmpty
      ? null
      : customItems[random.nextInt(customItems.length)];
  final List<String> frames = List<String>.of(images)..shuffle(random);
  return <HuiIcon>[
    if (images.isNotEmpty)
      HuiTextImageIcon(
        images[random.nextInt(images.length)],
        showcaseDisplayStyle(random, mood),
      ),
    if (images.length >= 2)
      HuiAnimatedImageIcon(
        frames.take(math.min(4, frames.length)).toList(),
        2 + random.nextInt(10),
        showcaseDisplayStyle(random, mood),
      ),
    ?customItem == null
        ? null
        : HuiCustomItemIcon(
            customItem.provider,
            customItem.id,
            1,
            showcaseDisplayStyle(random, mood),
          ),
  ];
}

HuiIcon _randomIconOfType(
  EditorStore store,
  math.Random random,
  ShowcaseMood mood,
  String type,
) {
  final HuiIcon icon = switch (type) {
    'item' => HuiItemIcon(
      _material(store, random),
      1 + random.nextInt(4),
      random.nextInt(8),
      showcaseDisplayStyle(random, mood),
    ),
    'block' => HuiBlockIcon(
      _blockMaterial(random),
      showcaseDisplayStyle(random, mood),
    ),
    'entity' => HuiEntityIcon(
      showcasePick(random, huiSpawnableLivingEntityTypes),
      0.55 + random.nextDouble() * 0.4,
      0.55 + random.nextDouble() * 0.4,
    ),
    'playerHead' => HuiPlayerHeadIcon(
      showcasePick(random, <String>[
        '%player_name%',
        '%player%',
        '{{player.name}}',
        'Notch',
      ]),
      showcaseDisplayStyle(random, mood),
      random.nextBool() ? null : 20 + random.nextInt(41),
    ),
    'textImage' ||
    'animatedTextImage' ||
    'customItem' => _availableAssetIcons(store, random, mood).firstWhere(
      (HuiIcon icon) => icon.type == type,
      orElse: () => HuiTextIcon(
        '${mood.legacy}${showcaseAlignment(random, showcasePick(random, showcaseStatusWords)).text}',
        showcaseDisplayStyle(random, mood),
        10,
      ),
    ),
    _ => HuiTextIcon(
      '${mood.legacy}&l${showcaseAlignment(random, showcasePick(random, showcaseStatusWords)).text}\n'
      '&7{{ player.name }}',
      showcaseDisplayStyle(random, mood),
      5 + random.nextInt(26),
    ),
  };
  if (icon is HuiTextIcon) {
    icon.box = showcaseBox(random, mood);
  }
  return icon;
}

String _material(EditorStore store, math.Random random) {
  final List<String> known = store.catalogs.materialKeys.toList();
  if (known.isNotEmpty) return known[random.nextInt(known.length)];
  return showcasePick(
    random,
    showcaseDrops.map((ShowcaseDrop drop) => drop.material).toList(),
  );
}

String _blockMaterial(math.Random random) {
  final List<String> blocks = showcaseBlockDecorations
      .where(huiIsBlockLikeMaterial)
      .toList();
  return blocks.isEmpty ? 'stone' : showcasePick(random, blocks);
}

String _sound(EditorStore store, math.Random random) {
  final List<String> known = store.catalogs.soundKeys.toList();
  if (known.isNotEmpty) return known[random.nextInt(known.length)];
  const List<String> fallback = <String>[
    'ui.button.click',
    'block.note_block.harp',
    'entity.experience_orb.pickup',
  ];
  return fallback[random.nextInt(fallback.length)];
}
