part of '../showcase_randomizer.dart';

HuiPreviewDoc _buildRandomStoragePreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int columns = 5 + random.nextInt(3);
  final int rows = 2 + random.nextInt(2);
  final int slots = columns * rows;
  final int pulseRate = 3 + random.nextInt(7);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['CHEST', 'TRAPPED_CHEST', 'BARREL'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Ghostwood Storehouse',
          'Packard Mill Inventory',
          'Bookhouse Supply Cache',
        ]),
        'columns': columns,
        'rows': rows,
        'slots': slots,
        'pulseRate': pulseRate,
        'panelWidth': columns * 22 + 34,
        'panelHeight': rows * 22 + 58,
      },
    ),
    variants: <HuiPreviewVariant>[
      HuiPreviewVariant(
        blocks: <String>['TRAPPED_CHEST'],
        vars: <String, dynamic>{
          'title': 'Palmer House Lockbox',
          'accent': '#FF5577',
          'fill': '#FFFF3355',
          'pulse': '#FFFFB3C4',
        },
      ),
      HuiPreviewVariant(
        blocks: <String>['BARREL'],
        vars: <String, dynamic>{
          'title': 'Roadhouse Barrel',
          'accent': '#F2D451',
        },
      ),
    ],
    card: _previewCard(82 + columns * 4),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.columns', varName: 'scan'),
        x: 'round((scan - (vars.columns - 1) / 2) * 22)',
        y: 'round(vars.rows * 11 + 11)',
        size: 5,
        color:
            'scan == mod(floor(time / vars.pulseRate), vars.columns) '
            '? vars.pulse : mix(vars.idle, vars.fill, '
            '(sin(time / vars.pulseRate + scan) + 1) / 5)',
      ),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'i'),
        x: 'round((mod(i, vars.columns) - (vars.columns - 1) / 2) * 22)',
        y: 'round(((vars.rows - 1) / 2 - floor(i / vars.columns)) * 22)',
        size: 18,
        index: 'i',
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: '-round(vars.rows * 11 + 14)',
        text:
            "'&7Loaded &f' + str(inventory.occupied) + '&8/' + "
            "str(inventory.size) + ' &8• &7Capacity &f' + "
            'round(inventory.occupied * 100 / max(inventory.size, 1)) + "%"',
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomChiseledBookshelfPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int pulseRate = 4 + random.nextInt(6);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['CHISELED_BOOKSHELF'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Bookhouse Archive',
          'Ghostwood Reading Room',
          'Owl Cave Records',
        ]),
        'columns': 3,
        'rows': 2,
        'slots': 6,
        'pulseRate': pulseRate,
        'panelWidth': 136,
        'panelHeight': 102,
      },
    ),
    card: _previewCard(76),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        z: '2 + smoothstep(0, 1, (sin(time / vars.pulseRate) + 1) / 2)',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'shelf'),
        x: 'round((mod(shelf, vars.columns) - 1) * 30)',
        y: 'round((0.5 - floor(shelf / vars.columns)) * 26)',
        size: '16 + abs(cos(time / vars.pulseRate + shelf)) * 2',
        color:
            'mix(rgb(80, 48, 24), argb(255, 228, 184, 92), '
            'smoothstep(0, 1, (sin(time / vars.pulseRate + shelf) + 1) / 2))',
      ),
      HuiPreviewElement(
        'slot',
        z: 5,
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'book'),
        x: 'round((mod(book, vars.columns) - 1) * 30)',
        y: 'round((0.5 - floor(book / vars.columns)) * 26)',
        size: 18,
        index: 'book',
        wellColor: 'alpha(vars.wellColor, 210)',
      ),
      HuiPreviewElement(
        'label',
        z: 7,
        x: 0,
        y: -36,
        background: 'alpha(vars.panelColor, 180)',
        text:
            "'&7Volumes &f' + str(inventory.occupied) + '&8/' + "
            "str(min(inventory.size, vars.slots)) + ' &8• &7Ink ' + "
            'hex(vars.fill)',
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomDispenserPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int pulseRate = 3 + random.nextInt(5);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['DISPENSER', 'DROPPER'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': 'Ghostwood Dispenser',
        'slots': 9,
        'pulseRate': pulseRate,
        'panelWidth': 142,
        'panelHeight': 126,
      },
    ),
    variants: <HuiPreviewVariant>[
      HuiPreviewVariant(
        blocks: <String>['DROPPER'],
        vars: <String, dynamic>{
          'title': 'Packard Dropper',
          'accent': theme.accent,
        },
      ),
    ],
    card: _previewCard(78),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'slot'),
        x: 'round((mod(slot, 3) - 1) * 24)',
        y: 'round((1 - floor(slot / 3)) * 24)',
        size: 18,
        index: 'slot',
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'cell',
        z: '3 + mod(floor(time.ticks / vars.pulseRate), 2)',
        repeat: HuiPreviewRepeat(count: 8, varName: 'port'),
        x: 'round(cos(port * 0.785398) * 50)',
        y: 'round(sin(port * 0.785398) * 38)',
        size: '4 + abs(cos(time / vars.pulseRate + port)) * 3',
        color:
            'port == mod(floor(time / vars.pulseRate), 8) '
            '? vars.pulse : vars.idle',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -48,
        background: 'alpha(vars.panelColor, 192)',
        text:
            "'&7Payload &f' + str(inventory.occupied) + '&8/' + "
            "str(inventory.size) + ' &8• &7Cycle &f' + "
            'str(mod(floor(time.seconds), 8) + 1)',
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomHopperPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int pulseRate = 3 + random.nextInt(7);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['HOPPER'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': 'Packard Transfer Hopper',
        'slots': 5,
        'pulseRate': pulseRate,
        'panelWidth': 154,
        'panelHeight': 88,
      },
    ),
    card: _previewCard(84),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'flow'),
        x: 'round(lerp(-48, 48, flow / max(vars.slots - 1, 1)))',
        y: 20,
        size: '5 + smoothstep(-1, 1, sin(time / vars.pulseRate + flow)) * 3',
        color:
            'flow <= mod(floor(time / vars.pulseRate), vars.slots) '
            '? vars.fill : vars.idle',
      ),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'slot'),
        x: 'round(lerp(-48, 48, slot / max(vars.slots - 1, 1)))',
        y: -4,
        size: 18,
        index: 'slot',
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -28,
        background: 'alpha(vars.panelColor, 176)',
        text:
            "'&7Transfer load &f' + str(inventory.occupied) + '&8/' + "
            'str(min(inventory.size, vars.slots))',
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomShelfPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int slots = 4 + random.nextInt(5);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['*_SHELF'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': 'Great Northern Shelf',
        'slots': slots,
        'panelWidth': slots * 23 + 34,
        'panelHeight': 88,
      },
    ),
    card: _previewCard(82),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'grain'),
        x: 'round((grain - (vars.slots - 1) / 2) * 23)',
        y: 18,
        size: '4 + pow((sin(time / 7 + grain) + 1) / 2, 2) * 4',
        color:
            'mix(vars.idle, vars.fill, '
            'smoothstep(0, 1, (cos(time / 7 + grain) + 1) / 2))',
      ),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'slot'),
        x: 'round((slot - (vars.slots - 1) / 2) * 23)',
        y: -4,
        size: 18,
        index: 'slot',
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -30,
        background: 'alpha(vars.panelColor, 180)',
        text:
            "'&7Shelf &f' + str(inventory.occupied) + '&8/' + "
            "str(vars.slots) + ' &8• &7Level &f' + str(player.level)",
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomLockedPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final bool animatedFrame = random.nextBool();
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      special: 'locked',
      priority: 20,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': 'Restricted',
        'cells': 4,
        'panelWidth': 132,
        'panelHeight': 86,
      },
    ),
    card: HuiPreviewCard(
      framed: animatedFrame ? 'mod(floor(time.seconds), 2) == 0' : false,
      title: "'&c&l' + vars.title",
      accent: 'vars.accent',
      minHalfWidth: 72,
    ),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        visible: 'player.health > 0',
        repeat: HuiPreviewRepeat(count: 'vars.cells', varName: 'lock'),
        x: 'round((lock - 1.5) * 22)',
        y: 4,
        size: '12 + abs(sin(time.ms / 500 + lock)) * 4',
        color:
            'mix(vars.idle, vars.pulse, '
            'smoothstep(0, 1, (sin(time / 5 + lock) + 1) / 2))',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -24,
        background: 'alpha(argb(220, 24, 12, 18), 210)',
        text:
            "'&cAccess denied &8• &7' + "
            "papi('player_name', player.name) + ' &8• &7' + "
            "fixed(metric('react.tick-ms', 50), 1) + 'ms &8• &7' + "
            "str(number('42') + papiNumber('player_level', player.level))",
      ),
    ],
  );
}
