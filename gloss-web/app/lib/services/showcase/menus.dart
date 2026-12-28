part of '../showcase_randomizer.dart';

final class _MenuShowcaseContext {
  _MenuShowcaseContext({
    required this.store,
    required this.random,
    required this.mood,
    required this.server,
    required this.glyph,
    required this.backgroundArgb,
    required this.soundPitch,
  });

  final EditorStore store;
  final math.Random random;
  final ShowcaseMood mood;
  final String server;
  final String glyph;
  final String backgroundArgb;
  final double soundPitch;
}

final class _MenuDestination {
  const _MenuDestination({
    required this.id,
    required this.label,
    required this.detail,
    required this.world,
    required this.x,
    required this.y,
    required this.z,
  });

  final String id;
  final String label;
  final String detail;
  final String world;
  final double x;
  final double y;
  final double z;
}

final class _MenuStatusRecipe {
  const _MenuStatusRecipe({
    required this.id,
    required this.condition,
    required this.expectedValue,
    required this.trueLabel,
    required this.falseLabel,
    required this.trueMessage,
    required this.falseMessage,
  });

  final String id;
  final String condition;
  final String expectedValue;
  final String trueLabel;
  final String falseLabel;
  final String trueMessage;
  final String falseMessage;
}

const List<_MenuDestination> _menuDestinations = <_MenuDestination>[
  _MenuDestination(
    id: 'spawn',
    label: 'Spawn',
    detail: 'Overworld plaza',
    world: 'minecraft:overworld',
    x: 0,
    y: 80,
    z: 0,
  ),
  _MenuDestination(
    id: 'ghostwood',
    label: 'Ghostwood',
    detail: 'Forest outpost',
    world: 'minecraft:overworld',
    x: 128,
    y: 72,
    z: -96,
  ),
  _MenuDestination(
    id: 'nether-hub',
    label: 'Nether Hub',
    detail: 'Nether concourse',
    world: 'minecraft:the_nether',
    x: 0,
    y: 80,
    z: 0,
  ),
  _MenuDestination(
    id: 'end-gateway',
    label: 'End Gateway',
    detail: 'Outer-island route',
    world: 'minecraft:the_end',
    x: 100,
    y: 64,
    z: 100,
  ),
];

const List<_MenuStatusRecipe> _menuStatusRecipes = <_MenuStatusRecipe>[
  _MenuStatusRecipe(
    id: 'staff-access',
    condition: '%player_is_op%',
    expectedValue: 'yes',
    trueLabel: 'Staff access',
    falseLabel: 'Player access',
    trueMessage: '<green>Staff tools are available.</green>',
    falseMessage: '<gray>Standard player tools are available.</gray>',
  ),
  _MenuStatusRecipe(
    id: 'world-status',
    condition: '%player_world%',
    expectedValue: 'world',
    trueLabel: 'Overworld',
    falseLabel: 'Other world',
    trueMessage: '<green>You opened this in the Overworld.</green>',
    falseMessage: '<gray>You opened this outside the Overworld.</gray>',
  ),
  _MenuStatusRecipe(
    id: 'vip-access',
    condition: '%player_has_permission_gloss.vip%',
    expectedValue: 'true',
    trueLabel: 'VIP access',
    falseLabel: 'Standard access',
    trueMessage: '<gold>VIP access is active.</gold>',
    falseMessage: '<gray>Standard access is active.</gray>',
  ),
];

HuiMenu buildRandomMenuShowcase(
  EditorStore store,
  math.Random random, {
  MenuShowcaseArchetype? archetype,
}) {
  if (archetype == null) {
    return _withMenuForms(_buildComposedMenu(store, random), store);
  }
  final MenuShowcaseArchetype selectedArchetype = archetype;
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final _MenuShowcaseContext context = _MenuShowcaseContext(
    store: store,
    random: random,
    mood: mood,
    server: showcasePick(random, showcaseServerNames),
    glyph: showcasePick(random, mood.glyphs),
    backgroundArgb: random.nextBool()
        ? '#B3000000'
        : '#66${mood.primary.substring(1)}',
    soundPitch: _round2(0.9 + random.nextDouble() * 0.2),
  );
  return _withMenuForms(switch (selectedArchetype) {
    MenuShowcaseArchetype.networkHub => _buildNetworkHubMenu(context),
    MenuShowcaseArchetype.wayfinder => _buildWayfinderMenu(context),
    MenuShowcaseArchetype.playerTools => _buildPlayerToolsMenu(context),
    MenuShowcaseArchetype.menuNavigator => _buildMenuNavigator(context),
  }, store);
}

Map<String, HuiRect> _menuShowcaseBounds(HuiMenu menu, EditorStore store) {
  final HuiMenu measured = HuiMenu.fromJson(menu.toJson())
    ..offset = Vec3.zero();
  measured.extras.remove('show');
  measured.variants.clear();
  for (final HuiComponent component in measured.components) {
    component.extras.remove('show');
  }
  final Map<String, HuiRect> bounds = <String, HuiRect>{};
  for (final bool toggled in <bool>[false, true]) {
    final CanvasScene scene = buildCanvasScene(
      menu: measured,
      uiScale: 1,
      trueRender: true,
      togglePreview: (String id) => toggled,
      textCache: McTextCache(),
      images: store.images,
      catalogs: store.catalogs,
    );
    for (final CanvasItem item in scene.items) {
      final HuiRect rect = spriteExtentFor(
        item,
        uiScale: 1,
      ).translate(item.anchor.x, item.anchor.y);
      final HuiRect? existing = bounds[item.selectionId];
      bounds[item.selectionId] = existing == null ? rect : existing.union(rect);
    }
  }
  return bounds;
}

HuiMenu _withMenuForms(HuiMenu menu, EditorStore store) {
  double bottom =
      _menuShowcaseBounds(menu, store).values.fold<double>(
        0,
        (double edge, HuiRect rect) => math.min(edge, rect.bottom),
      ) -
      0.4;
  for (int index = 0; index < 4; index++) {
    final String type = <String>['list', 'slider', 'field', 'tabs'][index];
    final HuiComponent component = HuiComponent(
      'form-$type',
      Vec3.zero(),
      createDefaultComponentData(type),
    );
    menu.components.add(component);
    final HuiRect rect = _menuShowcaseBounds(menu, store)[component.id]!;
    component.offset.x = -rect.x;
    component.offset.y = bottom - rect.top;
    bottom -= rect.h + 0.4;
  }
  return menu;
}

void _spaceComposedMenu(HuiMenu menu, EditorStore store, int columns) {
  final Map<String, HuiRect> bounds = _menuShowcaseBounds(menu, store);
  final List<HuiComponent> features = menu.components.skip(1).toList();
  final int rows = (features.length / columns).ceil();
  final List<double> widths = List<double>.filled(columns, 0);
  final List<double> heights = List<double>.filled(rows, 0);
  for (int index = 0; index < features.length; index++) {
    final HuiRect rect = bounds[features[index].id]!;
    widths[index % columns] = math.max(widths[index % columns], rect.w);
    heights[index ~/ columns] = math.max(heights[index ~/ columns], rect.h);
  }
  final double totalWidth =
      widths.fold<double>(0, (double sum, double width) => sum + width) +
      (columns - 1) * 0.5;
  final double totalHeight =
      heights.fold<double>(0, (double sum, double height) => sum + height) +
      (rows - 1) * 0.5;
  double rowTop = totalHeight / 2;
  for (int row = 0; row < rows; row++) {
    double left = -totalWidth / 2;
    for (int column = 0; column < columns; column++) {
      final int index = row * columns + column;
      if (index >= features.length) break;
      final HuiComponent component = features[index];
      final HuiRect rect = bounds[component.id]!;
      component.offset.x += left + widths[column] / 2 - rect.x;
      component.offset.y += rowTop - heights[row] / 2 - rect.y;
      left += widths[column] + 0.5;
    }
    rowTop -= heights[row] + 0.5;
  }
  final HuiComponent title = menu.components.first;
  final HuiRect titleBounds = bounds[title.id]!;
  title.offset.x -= titleBounds.x;
  title.offset.y += totalHeight / 2 + 0.5 - titleBounds.bottom;
}

HuiMenu _buildComposedMenu(EditorStore store, math.Random random) {
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  final int columns = 2 + random.nextInt(3);
  final int rows = 2 + random.nextInt(3);
  final double spacingX = _band(random, (0.8, 1.6), 2);
  final double spacingY = _band(random, (0.65, 1.1), 2);
  final bool stagger = random.nextBool();
  final bool curved = random.nextBool();
  final List<HuiComponent> components = <HuiComponent>[
    HuiComponent(
      'showcase-title',
      Vec3(0, (rows + 1) * spacingY / 2, 0),
      HuiDecorationData(
        HuiTextIcon(
          showcaseRichText(
            random,
            mood,
            showcasePick(random, showcaseServerNames),
          ),
          showcaseDisplayStyle(random, mood),
          1 + random.nextInt(20),
        )..box = showcaseBox(random, mood),
      ),
    ),
  ];
  final List<String> types = <String>[
    'text',
    'item',
    'block',
    'playerHead',
    'entity',
    ..._availableAssetIconTypes(store),
  ]..shuffle(random);
  for (int index = 0; index < columns * rows; index++) {
    final int row = index ~/ columns;
    final int column = index % columns;
    final double x =
        (column - (columns - 1) / 2) * spacingX +
        (stagger && row.isOdd ? spacingX / 3 : 0);
    final Vec3 offset = Vec3(
      x,
      ((rows - 1) / 2 - row) * spacingY,
      curved ? _round2(x * x * 0.12) : _band(random, (-0.1, 0.1), 2),
    );
    final HuiComponentData data = switch (index % 3) {
      0 => _randomButtonData(store, random, componentOffset: offset),
      1 => _randomToggleData(store, random),
      _ => HuiDecorationData(
        _randomIconOfType(store, random, mood, types[index % types.length]),
      ),
    };
    if (data is HuiButtonData) {
      data.icon = _randomIconOfType(
        store,
        random,
        mood,
        types[index % types.length],
      );
    }
    components.add(
      HuiComponent('feature-${index + 1}', offset, data)
        ..extras['show'] = showcaseShow(random, allowHidden: true),
    );
  }
  final HuiMenu menu = HuiMenu(
    offset: Vec3(
      _band(random, (-0.3, 0.3), 2),
      _band(random, (1.2, 2.2), 2),
      _band(random, (2.5, 5), 2),
    ),
    lockPosition: random.nextBool(),
    followPlayer: random.nextBool(),
    maxDistance: random.nextBool() ? null : _band(random, (8, 48), 1),
    closeOnDeath: random.nextBool(),
    closeOnTeleport: random.nextBool(),
    components: components,
    particleLayers: showcaseParticleLayers(
      random,
      mood,
      scopes: <String>[
        'projection',
        'component',
        'text',
        'line',
        'span',
        'local',
      ],
      componentId: 'showcase-title',
    ),
  )..extras['show'] = showcaseShow(random, viewerAware: true);
  _spaceComposedMenu(menu, store, columns);
  return menu;
}

HuiMenu _buildNetworkHubMenu(_MenuShowcaseContext context) {
  const List<(String, String, String)> realms = <(String, String, String)>[
    ('lobby', 'Lobby', 'Network welcome'),
    ('survival-1', 'Survival', 'Main survival realm'),
    ('creative', 'Creative', 'Creative plots'),
    ('events', 'Events', 'Live event server'),
  ];
  final List<HuiComponent> components = <HuiComponent>[
    _menuTitle(context, context.server, 'Choose a server'),
    _menuOrnament(context, Vec3(-2.15, 1.35, 0)),
    _menuStatus(
      context,
      'network-status',
      Vec3(2.15, 1.35, 0),
      '&a● &fNETWORK ONLINE',
    ),
  ];
  for (int index = 0; index < realms.length; index++) {
    final (String, String, String) realm = realms[index];
    components.add(
      _menuButton(
        context,
        id: 'connect-${realm.$1}',
        offset: _menuGridOffset(index, realms.length),
        label: realm.$2,
        detail: realm.$3,
        actions: <HuiAction>[HuiConnectAction(realm.$1)],
      ),
    );
  }
  components.add(
    _menuNavigationButton(
      context,
      id: 'close-menu',
      offset: Vec3(0, -1.15, 0),
      label: 'Close',
      detail: 'Return to the game',
      mode: 'close',
    ),
  );
  return _menuDocument(context, components, maxDistance: 24);
}

HuiMenu _buildWayfinderMenu(_MenuShowcaseContext context) {
  final List<HuiComponent> components = <HuiComponent>[
    _menuTitle(context, '${context.server} Wayfinder', 'Choose a destination'),
    _menuOrnament(context, Vec3(-2.15, 1.35, 0)),
    _menuStatus(
      context,
      'route-count',
      Vec3(2.15, 1.35, 0),
      '&f${_menuDestinations.length} &7DESTINATIONS',
    ),
  ];
  for (int index = 0; index < _menuDestinations.length; index++) {
    final _MenuDestination destination = _menuDestinations[index];
    components.add(
      _menuButton(
        context,
        id: 'travel-${destination.id}',
        offset: _menuGridOffset(index, _menuDestinations.length),
        label: destination.label,
        detail: destination.detail,
        actions: <HuiAction>[
          HuiTeleportAction(
            destination.world,
            destination.x,
            destination.y,
            destination.z,
            0,
            0,
          ),
        ],
      ),
    );
  }
  components.add(
    _menuNavigationButton(
      context,
      id: 'back-menu',
      offset: Vec3(0, -1.15, 0),
      label: 'Back',
      detail: 'Previous menu',
      mode: 'back',
    ),
  );
  return _menuDocument(context, components, maxDistance: 24);
}

HuiMenu _buildPlayerToolsMenu(_MenuShowcaseContext context) {
  final _MenuStatusRecipe status = showcasePick(
    context.random,
    _menuStatusRecipes,
  );
  return _menuDocument(context, <HuiComponent>[
    _menuTitle(context, '${context.server} Tools', 'Player utilities'),
    HuiComponent(
      'viewer-head',
      Vec3(-2.15, 1.35, 0),
      HuiDecorationData(
        HuiPlayerHeadIcon(
          '%player_name%',
          _menuIconStyle(context, ornament: true),
          20,
        ),
      ),
    ),
    _menuOrnament(context, Vec3(2.15, 1.35, 0)),
    _menuButton(
      context,
      id: 'command-spawn',
      offset: Vec3(-1.15, 0.5, 0),
      label: 'Spawn',
      detail: 'Run /spawn',
      actions: <HuiAction>[HuiCommandAction('/spawn', 'player')],
    ),
    _menuButton(
      context,
      id: 'command-help',
      offset: Vec3(1.15, 0.5, 0),
      label: 'Help',
      detail: 'Run /help',
      actions: <HuiAction>[HuiCommandAction('/help', 'player')],
    ),
    _menuButton(
      context,
      id: 'command-daylight',
      offset: Vec3(-1.15, -0.3, 0),
      label: 'Daylight',
      detail: 'Query server time',
      actions: <HuiAction>[
        HuiMessageAction('<gray>Checking the server daylight time.</gray>'),
        HuiCommandAction('time query daytime', 'server'),
      ],
    ),
    HuiComponent(
      status.id,
      Vec3(1.15, -0.3, 0),
      _menuStatusToggle(context, status),
    ),
    _menuNavigationButton(
      context,
      id: 'close-menu',
      offset: Vec3(0, -1.15, 0),
      label: 'Close',
      detail: 'Return to the game',
      mode: 'close',
    ),
  ], maxDistance: 16);
}

HuiMenu _buildMenuNavigator(_MenuShowcaseContext context) {
  final List<String> targets = <String>[
    for (final WorkspaceDoc document in context.store.workspace.docs)
      if (DocumentTypeRegistry.of(document.kind) is MenuDocumentType &&
          document.runtimeId != null &&
          document.id != context.store.workspace.activeId)
        document.runtimeId!,
  ]..sort();
  final List<
    ({String id, String label, String detail, HuiNavigateAction action})
  >
  routes =
      <({String id, String label, String detail, HuiNavigateAction action})>[
        for (final (int, String) entry in targets.take(4).indexed)
          (
            id: 'open-${entry.$1 + 1}-${_menuComponentSlug(entry.$2)}',
            label: _menuTargetLabel(entry.$2),
            detail: entry.$2,
            action: HuiNavigateAction(entry.$2, 'push'),
          ),
      ];
  if (routes.isEmpty) {
    routes.addAll(
      <({String id, String label, String detail, HuiNavigateAction action})>[
        (
          id: 'home-menu',
          label: 'Home',
          detail: 'Root menu',
          action: HuiNavigateAction('', 'home'),
        ),
        (
          id: 'back-menu',
          label: 'Back',
          detail: 'Previous menu',
          action: HuiNavigateAction('', 'back'),
        ),
        (
          id: 'close-menu',
          label: 'Close',
          detail: 'Return to the game',
          action: HuiNavigateAction('', 'close'),
        ),
      ],
    );
  } else {
    routes.add((
      id: 'back-menu',
      label: 'Back',
      detail: 'Previous menu',
      action: HuiNavigateAction('', 'back'),
    ));
  }
  final List<HuiComponent> components = <HuiComponent>[
    _menuTitle(context, '${context.server} Menus', 'Choose a page'),
    _menuOrnament(context, Vec3(-2.15, 1.35, 0)),
    _menuStatus(
      context,
      'route-count',
      Vec3(2.15, 1.35, 0),
      '&f${routes.length} &7ROUTES',
    ),
  ];
  for (int index = 0; index < routes.length; index++) {
    final ({String id, String label, String detail, HuiNavigateAction action})
    route = routes[index];
    components.add(
      _menuButton(
        context,
        id: route.id,
        offset: _menuGridOffset(index, routes.length),
        label: route.label,
        detail: route.detail,
        actions: <HuiAction>[route.action],
      ),
    );
  }
  return _menuDocument(context, components, maxDistance: 16);
}

HuiMenu _menuDocument(
  _MenuShowcaseContext context,
  List<HuiComponent> components, {
  required double maxDistance,
}) => HuiMenu(
  offset: Vec3(
    0,
    _round2(1.6 + context.random.nextDouble() * 0.2),
    _round2(2.5 + context.random.nextDouble() * 0.3),
  ),
  lockPosition: false,
  followPlayer: true,
  maxDistance: maxDistance,
  closeOnDeath: true,
  closeOnTeleport: true,
  components: components,
);

HuiComponent _menuTitle(
  _MenuShowcaseContext context,
  String title,
  String subtitle,
) => HuiComponent(
  'showcase-title',
  Vec3(0, 1.45, 0),
  HuiDecorationData(
    HuiTextIcon(
      '${context.mood.legacy}&l${showcaseAlignment(context.random, title).text}\n&7$subtitle',
      _menuIconStyle(context, title: true),
      10,
    ),
  ),
);

HuiComponent _menuStatus(
  _MenuShowcaseContext context,
  String id,
  Vec3 offset,
  String text,
) => HuiComponent(
  id,
  offset,
  HuiDecorationData(HuiTextIcon(text, _menuIconStyle(context, ornament: true))),
);

HuiComponent _menuOrnament(_MenuShowcaseContext context, Vec3 offset) =>
    HuiComponent(
      'brand-ornament',
      offset,
      HuiDecorationData(_menuOrnamentIcon(context)),
    );

HuiIcon _menuOrnamentIcon(_MenuShowcaseContext context) {
  final List<String> images =
      context.store.images?.paths.toList() ?? <String>[];
  images.sort();
  final List<CustomItemEntry> customItems =
      context.store.catalogs.customItems.items;
  final List<String> available = <String>[
    if (images.isNotEmpty) 'textImage',
    if (images.length >= 2) 'animatedTextImage',
    if (customItems.isNotEmpty) 'customItem',
  ];
  if (available.isEmpty) {
    return HuiTextIcon(
      '${context.mood.legacy}&l${context.glyph}',
      _menuIconStyle(context, ornament: true),
    );
  }
  return switch (showcasePick(context.random, available)) {
    'textImage' => HuiTextImageIcon(
      showcasePick(context.random, images),
      _menuIconStyle(context, ornament: true),
    ),
    'animatedTextImage' => HuiAnimatedImageIcon(
      images.take(math.min(4, images.length)).toList(),
      6,
      _menuIconStyle(context, ornament: true),
    ),
    _ => _menuCustomItemIcon(context, customItems),
  };
}

HuiCustomItemIcon _menuCustomItemIcon(
  _MenuShowcaseContext context,
  List<CustomItemEntry> customItems,
) {
  final CustomItemEntry item = showcasePick(context.random, customItems);
  return HuiCustomItemIcon(
    item.provider,
    item.id,
    1,
    _menuIconStyle(context, ornament: true),
  );
}

HuiComponent _menuButton(
  _MenuShowcaseContext context, {
  required String id,
  required Vec3 offset,
  required String label,
  required String detail,
  required List<HuiAction> actions,
}) => HuiComponent(
  id,
  offset,
  HuiButtonData(
    0.08,
    <HuiAction>[_menuFeedback(context), ...actions],
    HuiTextIcon(
      '${context.mood.legacy}&l$label\n&7$detail',
      _menuIconStyle(context),
    ),
    HuiHitbox(0.95, 0.32, Vec3(0, 0, 0.02), HuiHitboxAnchor.button),
    huiRuntimeDefaultHoverDurationTicks,
    HuiHoverEasing.easeOutCubic,
  ),
);

HuiComponent _menuNavigationButton(
  _MenuShowcaseContext context, {
  required String id,
  required Vec3 offset,
  required String label,
  required String detail,
  required String mode,
}) => _menuButton(
  context,
  id: id,
  offset: offset,
  label: label,
  detail: detail,
  actions: <HuiAction>[HuiNavigateAction('', mode)],
);

HuiToggleData _menuStatusToggle(
  _MenuShowcaseContext context,
  _MenuStatusRecipe status,
) => HuiToggleData(
  0.08,
  status.condition,
  status.expectedValue,
  <HuiAction>[_menuFeedback(context), HuiMessageAction(status.trueMessage)],
  <HuiAction>[_menuFeedback(context), HuiMessageAction(status.falseMessage)],
  HuiTextIcon(
    '&a&l${status.trueLabel}\n&7Detected at open',
    _menuIconStyle(context),
  ),
  HuiTextIcon(
    '&7&l${status.falseLabel}\n&fDetected at open',
    _menuIconStyle(context),
  ),
  HuiHitbox(0.95, 0.32, Vec3(0, 0, 0.02), HuiHitboxAnchor.button),
  huiRuntimeDefaultHoverDurationTicks,
  HuiHoverEasing.easeOutCubic,
);

HuiSoundAction _menuFeedback(_MenuShowcaseContext context) =>
    HuiSoundAction('ui.button.click', 'player', 0.8, context.soundPitch);

Vec3 _menuGridOffset(int index, int count) {
  final int row = index ~/ 2;
  final bool centered = count.isOdd && index == count - 1;
  return Vec3(centered ? 0 : (index.isEven ? -1.15 : 1.15), 0.5 - row * 0.8, 0);
}

String _menuTargetLabel(String target) {
  final String leaf = target.split('/').last;
  final List<String> words = leaf
      .replaceAll(RegExp('[-_]+'), ' ')
      .split(' ')
      .where((String word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return 'Menu';
  return words
      .map(
        (String word) =>
            '${word.substring(0, 1).toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

String _menuComponentSlug(String target) => target
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

HuiIconStyle _menuIconStyle(
  _MenuShowcaseContext context, {
  bool title = false,
  bool ornament = false,
}) {
  final double scale = title ? 0.72 : (ornament ? 0.76 : 0.82);
  return HuiIconStyle(
    billboard: 'fixed',
    shadow: true,
    seeThrough: false,
    textAlignment: 'center',
    backgroundArgb: context.backgroundArgb,
    textOpacity: 255,
    lineWidth: title ? 260 : 180,
    blockLight: 15,
    skyLight: 15,
    viewRange: 1.5,
    shadowRadius: 0.18,
    shadowStrength: 0.7,
    cullingWidth: title ? 5 : 3,
    cullingHeight: title ? 1.5 : 1,
    glowColor: title ? '#FF${context.mood.primary.substring(1)}' : null,
    scaleX: scale,
    scaleY: scale,
    scaleZ: scale,
  );
}
