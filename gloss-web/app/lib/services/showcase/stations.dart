part of '../showcase_randomizer.dart';

HuiPreviewDoc _buildRandomBrewingPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int segments = 7 + random.nextInt(5);
  final int bubbles = 4 + random.nextInt(4);
  final int pulseRate = 2 + random.nextInt(6);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['BREWING_STAND'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Jacoby Formula',
          'Blue Rose Distillery',
          'Black Lodge Elixir',
        ]),
        'segments': segments,
        'bubbles': bubbles,
        'pulseRate': pulseRate,
        'panelWidth': 176,
        'panelHeight': 124,
      },
    ),
    card: random.nextInt(4) == 0 ? null : _previewCard(94),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement('slot', x: 0, y: 24, size: 20, index: 3),
      HuiPreviewElement('slot', x: -54, y: 24, size: 20, index: 4),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 3, varName: 'bottle'),
        x: '(bottle - 1) * 28',
        y: -14,
        size: 20,
        index: 'bottle',
      ),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.segments', varName: 'i'),
        x: 56,
        y: '28 - i * 7',
        size: 5,
        color:
            'i < floor(clamp(1 - brewTime / max(brewTotal, 1), 0, 1) '
            '* vars.segments) ? mix(vars.fill, vars.pulse, '
            '(sin(time / vars.pulseRate + i) + 1) / 2) : vars.wellColor',
      ),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.bubbles', varName: 'bubble'),
        x: '-24 + bubble * 8',
        y: '10 + mod(bubble, 3) * 7',
        size: '4 + mod(bubble, 3)',
        color:
            'brewTime > 0 ? palette([vars.fill, vars.pulse, vars.chase], '
            'floor(time / vars.pulseRate) + bubble) : vars.idle',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -40,
        text:
            "brewTime > 0 ? vars.stateColor + '&lBREWING &f' + "
            'round(clamp(1 - brewTime / max(brewTotal, 1), 0, 1) * 100) '
            "+ '%' : '&7Waiting for a complete recipe'",
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -54,
        text:
            "'&7Fuel &e' + str(fuelLevel) + '&8/' + str(maxFuel) + "
            "' &8• &7Bottles &d' + str((occupied(0) ? 1 : 0) + "
            '(occupied(1) ? 1 : 0) + (occupied(2) ? 1 : 0))',
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomBeehivePreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int columns = 3 + random.nextInt(3);
  final int rows = 2 + random.nextInt(2);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['BEEHIVE', 'BEE_NEST'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Ghostwood Apiary',
          'Pearl Lakes Honey',
          'Glastonbury Hive',
        ]),
        'columns': columns,
        'rows': rows,
        'cells': columns * rows,
        'panelWidth': columns * 24 + 52,
        'panelHeight': rows * 22 + 62,
      },
    ),
    variants: <HuiPreviewVariant>[
      HuiPreviewVariant(
        blocks: <String>['BEE_NEST'],
        vars: <String, dynamic>{'title': 'Ghostwood Wild Hive'},
      ),
    ],
    card: _previewCard(82),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.cells', varName: 'cell'),
        x: 'round((mod(cell, vars.columns) - (vars.columns - 1) / 2) * 23)',
        y: 'round(((vars.rows - 1) / 2 - floor(cell / vars.columns)) * 21)',
        size: '14 + mod(cell, 2) * 2',
        color:
            'cell < round(honey / max(maxHoney, 1) * vars.cells) '
            '? mix(vars.fill, vars.pulse, (sin(time / 9 + cell) + 1) / 2) '
            ': vars.wellColor',
      ),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 3, varName: 'bee'),
        x: '-24 + bee * 24',
        y: 'round(vars.rows * 11 + 9)',
        size: 'bee < bees ? 7 : 4',
        color:
            'bee < bees ? palette([vars.chase, vars.fill, vars.pulse], '
            'floor(time / 6) + bee) : vars.idle',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: '-round(vars.rows * 11 + 17)',
        text:
            "vars.stateColor + str(bees) + '&7/' + str(maxBees) + "
            "' bees &8• ' + vars.stateColor + str(honey) + '&7/' + "
            "str(maxHoney) + ' honey'",
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomCauldronPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int rings = 4 + random.nextInt(4);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>[
        'CAULDRON',
        'WATER_CAULDRON',
        'LAVA_CAULDRON',
        'POWDER_SNOW_CAULDRON',
      ],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': 'Sycamore Cauldron',
        'rings': rings,
        'fluidColor': theme.fill,
        'fluidPulse': theme.pulse,
        'panelWidth': 154,
        'panelHeight': 112,
      },
    ),
    variants: <HuiPreviewVariant>[
      HuiPreviewVariant(
        blocks: <String>['WATER_CAULDRON'],
        vars: <String, dynamic>{
          'title': 'Pearl Lakes Water',
          'fluidColor': '#FF3F9DFF',
          'fluidPulse': '#FFB8EDFF',
          'accent': '#5E82FF',
        },
      ),
      HuiPreviewVariant(
        blocks: <String>['LAVA_CAULDRON'],
        vars: <String, dynamic>{
          'title': 'Fire Walk Crucible',
          'fluidColor': '#FFFF6A1A',
          'fluidPulse': '#FFFFE05A',
          'accent': '#FF8A35',
        },
      ),
      HuiPreviewVariant(
        blocks: <String>['POWDER_SNOW_CAULDRON'],
        vars: <String, dynamic>{
          'title': 'Twin Peaks Snow',
          'fluidColor': '#FFCDEBFF',
          'fluidPulse': '#FFFFFFFF',
          'accent': '#CFE6FF',
        },
      ),
    ],
    card: _previewCard(84),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.rings', varName: 'ring'),
        x: 'round((ring - (vars.rings - 1) / 2) * 18)',
        y: 6,
        size: '12 + mod(ring, 2) * 4',
        color:
            'ring < ceil(level / max(maxLevel, 1) * vars.rings) '
            '? mix(vars.fluidColor, vars.fluidPulse, '
            '(sin(time / 8 + ring * 1.7) + 1) / 2) : vars.wellColor',
      ),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.rings', varName: 'ripple'),
        x: 'round((ripple - (vars.rings - 1) / 2) * 18)',
        y: -14,
        size: 4,
        color:
            'ripple == mod(floor(time / 5), vars.rings) '
            '? vars.fluidPulse : vars.idle',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -35,
        text:
            "level > 0 ? vars.stateColor + readable(fluid) + ' &f' + "
            "str(level) + '&7/' + str(maxLevel) : '&8Empty vessel'",
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomJukeboxPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int bars = 7 + random.nextInt(6);
  final int pulseRate = 2 + random.nextInt(5);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['JUKEBOX'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Roadhouse Now Playing',
          'Double R Hi-Fi',
          'Black Lodge Broadcast',
        ]),
        'bars': bars,
        'pulseRate': pulseRate,
        'panelWidth': 172,
        'panelHeight': 116,
      },
    ),
    card: _previewCard(92),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement('slot', x: -62, y: 4, size: 24, index: 0),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.bars', varName: 'bar'),
        x: '-38 + bar * 8',
        y: 8,
        size: '4 + mod(bar + floor(time / vars.pulseRate), 4) * 2',
        color:
            'playing ? palette([vars.fill, vars.pulse, vars.chase], '
            'floor(time / vars.pulseRate) + bar) : vars.idle',
      ),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.bars', varName: 'beat'),
        x: '-38 + beat * 8',
        y: -8,
        size: 4,
        color:
            'playing && beat == mod(floor(time / vars.pulseRate), vars.bars) '
            '? vars.pulse : vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -32,
        text:
            "record != '' ? (playing ? vars.stateColor + '&lPLAYING &f' + "
            "readable(record) : '&7Loaded &f' + readable(record)) "
            ": '&8No disc loaded'",
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -46,
        text:
            "playing ? select(['&d♪', '&5♫', '&f◆', '&d♫'], "
            "floor(time / vars.pulseRate)) + ' &7Live from the Roadhouse' "
            ": '&8Player standing by'",
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomEnderPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int columns = 6 + random.nextInt(3);
  final int rows = 2 + random.nextInt(2);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['ENDER_CHEST'],
      special: 'enderChest',
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Owl Cave Vault',
          'Between Two Worlds',
          'Black Lodge Storage',
        ]),
        'columns': columns,
        'rows': rows,
        'slots': columns * rows,
        'panelWidth': columns * 21 + 38,
        'panelHeight': rows * 21 + 62,
        'portal0': '#FF512A7A',
        'portal1': '#FFB152DA',
        'portal2': '#FF6FEAEA',
      },
    ),
    card: _previewCard(94),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 12, varName: 'star'),
        x: 'round((mod(star, 6) - 2.5) * 25)',
        y: 'round((floor(star / 6) * 2 - 1) * (vars.rows * 11 + 8))',
        size: '3 + mod(star, 3)',
        color:
            'palette([vars.portal0, vars.portal1, vars.portal2], '
            'floor(time / 5) + star)',
      ),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'i'),
        x: 'round((mod(i, vars.columns) - (vars.columns - 1) / 2) * 21)',
        y: 'round(((vars.rows - 1) / 2 - floor(i / vars.columns)) * 21)',
        size: 18,
        index: 'i',
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: '-round(vars.rows * 11 + 19)',
        text:
            "vars.stateColor + str(inventory.occupied) + '&7/' + "
            "str(inventory.size) + ' echoes stored between worlds'",
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomMobilePreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int slots = 5 + random.nextInt(4);
  final int trail = 8 + random.nextInt(5);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      entities: <String>[
        'CHEST_MINECART',
        'HOPPER_MINECART',
        '*_CHEST_BOAT',
        '*_CHEST_RAFT',
      ],
      special: 'anyInventoryHolder',
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Packard Mill Freight',
          'Ghostwood Night Train',
          'Pearl Lakes Cargo',
        ]),
        'slots': slots,
        'trail': trail,
        'panelWidth': slots * 22 + 44,
        'panelHeight': 106,
      },
    ),
    variants: <HuiPreviewVariant>[
      HuiPreviewVariant(
        entities: <String>['HOPPER_MINECART'],
        vars: <String, dynamic>{'title': 'Packard Transfer Line'},
      ),
    ],
    card: _previewCard(94),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.trail', varName: 'rail'),
        x: 'round((rail - (vars.trail - 1) / 2) * 12)',
        y: 26,
        size: 5,
        color:
            'rail == mod(floor(time / 4), vars.trail) ? vars.pulse '
            ': (rail < mod(floor(time / 4), vars.trail) '
            '? vars.fill : vars.idle)',
      ),
      HuiPreviewElement(
        'slot',
        repeat: HuiPreviewRepeat(count: 'vars.slots', varName: 'i'),
        x: 'round((i - (vars.slots - 1) / 2) * 22)',
        y: 0,
        size: 18,
        index: 'i',
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -28,
        text:
            "vars.stateColor + '&lIN TRANSIT &8• &7Cargo &f' + "
            "str(inventory.occupied) + '&8/' + str(inventory.size)",
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -42,
        text:
            "select(['&8Departed', '&7Crossing Ghostwood', '&fApproaching', "
            "vars.stateColor + 'Arrived'], floor(time / 20))",
      ),
    ],
  );
}

HuiPreviewDoc _buildRandomPoweredMinecartPreview(
  math.Random random,
  _PreviewFurnaceTheme theme,
) {
  final int cells = 6 + random.nextInt(4);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      entities: <String>['FURNACE_MINECART'],
      priority: 10,
      vars: <String, dynamic>{
        ..._previewThemeVars(theme),
        'title': showcasePick(random, <String>[
          'Ghostwood Furnace Cart',
          'Packard Rail Heater',
          'Blue Pine Engine',
        ]),
        'cells': cells,
        'panelWidth': cells * 13 + 42,
        'panelHeight': 88,
      },
    ),
    card: _previewCard(88),
    elements: <HuiPreviewElement>[
      _previewPanel(),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.cells', varName: 'i'),
        x: 'round((i - (vars.cells - 1) / 2) * 13)',
        y: 4,
        size: 9,
        color:
            'powered ? (i == mod(floor(time / 2), vars.cells) '
            '? vars.pulse : vars.fill) : vars.wellColor',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -22,
        text:
            "powered ? vars.stateColor + '&lPOWERED &8• &7Fuel &f' + "
            "str(fuelSeconds) + 's' : '&8Out of fuel'",
      ),
    ],
  );
}

Map<String, dynamic> _previewThemeVars(_PreviewFurnaceTheme theme) =>
    <String, dynamic>{
      'panelColor': theme.panelColor,
      'wellColor': theme.wellColor,
      'fill': theme.fill,
      'pulse': theme.pulse,
      'chase': theme.chase,
      'idle': theme.idle,
      'stateColor': theme.stateColor,
      'accent': theme.accent,
    };

HuiPreviewCard _previewCard(int minHalfWidth) => HuiPreviewCard(
  title: "'&f&l' + vars.title",
  accent: 'vars.accent',
  minHalfWidth: minHalfWidth,
);

HuiPreviewElement _previewPanel() => HuiPreviewElement(
  'panel',
  x: 0,
  y: -4,
  z: 1,
  width: 'vars.panelWidth',
  height: 'vars.panelHeight',
  color: 'vars.panelColor',
);
