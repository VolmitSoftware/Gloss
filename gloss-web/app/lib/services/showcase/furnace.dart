part of '../showcase_randomizer.dart';

enum PreviewShowcaseArchetype {
  beehive,
  brewingStand,
  cauldron,
  chest,
  chiseledBookshelf,
  dispenser,
  enderChest,
  furnace,
  furnaceMinecart,
  hopper,
  jukebox,
  locked,
  minecart,
  shelf,
}

HuiPreviewDoc buildRandomPreviewShowcase(
  math.Random random, {
  PreviewShowcaseArchetype? archetype,
}) {
  final PreviewShowcaseArchetype selectedArchetype =
      archetype ??
      PreviewShowcaseArchetype.values[random.nextInt(
        PreviewShowcaseArchetype.values.length,
      )];
  final _PreviewFurnaceTheme theme = showcasePick(
    random,
    _previewFurnaceThemes,
  );
  final HuiPreviewDoc doc = switch (selectedArchetype) {
    PreviewShowcaseArchetype.beehive => _buildRandomBeehivePreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.brewingStand => _buildRandomBrewingPreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.cauldron => _buildRandomCauldronPreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.chest => _buildRandomStoragePreview(random, theme),
    PreviewShowcaseArchetype.chiseledBookshelf =>
      _buildRandomChiseledBookshelfPreview(random, theme),
    PreviewShowcaseArchetype.dispenser => _buildRandomDispenserPreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.enderChest => _buildRandomEnderPreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.furnace => _buildRandomPreviewFurnaceLab(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.furnaceMinecart =>
      _buildRandomPoweredMinecartPreview(random, theme),
    PreviewShowcaseArchetype.hopper => _buildRandomHopperPreview(random, theme),
    PreviewShowcaseArchetype.jukebox => _buildRandomJukeboxPreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.locked => _buildRandomLockedPreview(random, theme),
    PreviewShowcaseArchetype.minecart => _buildRandomMobilePreview(
      random,
      theme,
    ),
    PreviewShowcaseArchetype.shelf => _buildRandomShelfPreview(random, theme),
  };
  final ShowcaseMood mood = showcasePick(random, showcaseMoods);
  doc.textStyle = showcaseDisplayStyle(random, mood);
  doc.itemStyle = showcaseDisplayStyle(random, mood);
  final HuiPreviewCard? card = doc.card;
  if (card != null) {
    card.padding = random.nextInt(17);
    card.borderWidth = random.nextInt(9);
    card.trayPadding = random.nextInt(11);
    card.titleHeight = 10 + random.nextInt(23);
    card.titleGap = random.nextInt(11);
    card.backgroundArgb = showcasePick(random, <String>[
      '#00000000',
      '#F21B1B22',
      '#99${mood.primary.substring(1)}',
    ]);
    card.trayArgb = showcasePick(random, <String>[
      '#00000000',
      '#FF33333E',
      '#66${mood.secondary.substring(1)}',
    ]);
    card.borderArgb = '#CC${mood.primary.substring(1)}';
    card.titleArgb = '#E6${mood.secondary.substring(1)}';
  }
  doc.match.priority = 8 + random.nextInt(7);
  doc.show = _showcasePreviewShow(random);
  doc.card?.show = _showcasePreviewShow(random);
  for (final HuiPreviewElement element in doc.elements) {
    element.show = _showcasePreviewShow(random);
    element.style = random.nextBool()
        ? showcaseDisplayStyle(random, mood)
        : null;
    if (element.type == 'label') {
      element.box = showcaseBox(random, mood);
    }
  }
  final String? cardTitle = doc.card?.title;
  if (cardTitle != null) {
    doc.card!.title = showcaseAlignmentExpression(
      random,
      '($cardTitle)',
      24 + random.nextInt(17),
    );
  }
  doc.particleLayers = showcaseParticleLayers(
    random,
    showcasePick(random, showcaseMoods),
    scopes: <String>['projection', 'label', 'text', 'line', 'local'],
  );
  return doc;
}

Object _showcasePreviewShow(math.Random random) =>
    showcasePick(random, <Object>[
      true,
      'time.seconds >= 0',
      'server.online >= 0',
      'player.health > 0',
    ]);

HuiPreviewDoc buildRandomPreviewFurnaceLab(math.Random random) =>
    _buildRandomPreviewFurnaceLab(
      random,
      showcasePick(random, _previewFurnaceThemes),
    );

HuiPreviewDoc _buildRandomPreviewFurnaceLab(
  math.Random random,
  _PreviewFurnaceTheme selected,
) {
  final int segments = 7 + random.nextInt(6);
  final int segmentGap = 6 + random.nextInt(3);
  final int segmentSize = 4 + random.nextInt(3);
  final int pulseRate = 3 + random.nextInt(6);
  return HuiPreviewDoc(
    match: HuiPreviewMatch(
      blocks: <String>['FURNACE', 'BLAST_FURNACE', 'SMOKER'],
      priority: 10,
      vars: <String, dynamic>{
        'style': 'furnace',
        'segments': segments,
        'segmentGap': segmentGap,
        'segmentSize': segmentSize,
        'pulseRate': pulseRate,
        'panelWidth': 156 + random.nextInt(29),
        'panelHeight': 104 + random.nextInt(21),
        'panelColor': selected.panelColor,
        'wellColor': selected.wellColor,
        'fill': selected.fill,
        'pulse': selected.pulse,
        'chase': selected.chase,
        'idle': selected.idle,
        'flame0': selected.flame0,
        'flame1': selected.flame1,
        'flame2': selected.flame2,
        'smoke0': '#FF5E5E66',
        'smoke1': '#FF8A8A92',
        'smoke2': '#FFB8B8C0',
        'activeItemKey': 'gloss.preview.state.smelting_item',
        'activeKey': 'gloss.preview.state.smelting',
        'stateColor': selected.stateColor,
        'surgeColor': selected.surgeColor,
        'titleKey': 'gloss.preview.theme.title.furnace',
        'accent': selected.accent,
      },
    ),
    variants: <HuiPreviewVariant>[
      HuiPreviewVariant(
        blocks: <String>['BLAST_FURNACE'],
        vars: <String, dynamic>{
          'style': 'blast',
          'fill': '#FF6FB8E8',
          'pulse': '#FFE8F7FF',
          'chase': '#FF4FA8D8',
          'idle': '#FF23262E',
          'flame0': '#FF4FA8E8',
          'flame1': '#FF8ED4FF',
          'flame2': '#FFE8F7FF',
          'activeItemKey': 'gloss.preview.state.blasting_item',
          'activeKey': 'gloss.preview.state.blasting',
          'stateColor': '<#6FB8E8>',
          'surgeColor': '<#E8F7FF>',
          'titleKey': 'gloss.preview.theme.title.blast_furnace',
          'accent': '#6FEAEA',
        },
      ),
      HuiPreviewVariant(
        blocks: <String>['SMOKER'],
        vars: <String, dynamic>{
          'style': 'smoker',
          'fill': '#FFC8893A',
          'pulse': '#FFF2C878',
          'chase': '#FF8A6234',
          'idle': '#FF2A2A33',
          'flame0': '#FFE25822',
          'flame1': '#FFF2A535',
          'flame2': '#FFC23B22',
          'activeItemKey': 'gloss.preview.state.smoking_item',
          'activeKey': 'gloss.preview.state.smoking',
          'stateColor': '<#C8893A>',
          'surgeColor': '<#F2C878>',
          'titleKey': 'gloss.preview.theme.title.smoker',
          'accent': '#F2D451',
        },
      ),
    ],
    card: HuiPreviewCard(
      title:
          "'&f&l' + (customName != '' ? customName : "
          'plain(lang(vars.titleKey)))',
      accent: 'vars.accent',
      minHalfWidth: 92,
    ),
    elements: <HuiPreviewElement>[
      HuiPreviewElement(
        'panel',
        x: 0,
        y: -8,
        width: 'vars.panelWidth',
        height: 'vars.panelHeight',
        color: 'vars.panelColor',
      ),
      HuiPreviewElement(
        'slot',
        x: -43,
        y: 14,
        size: 20,
        index: 0,
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'slot',
        x: -43,
        y: -10,
        size: 20,
        index: 1,
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'slot',
        x: 43,
        y: 14,
        size: 20,
        index: 2,
        wellColor: 'vars.wellColor',
      ),
      HuiPreviewElement(
        'cell',
        repeat: HuiPreviewRepeat(count: 'vars.segments', varName: 'i'),
        x: 'round((i - (vars.segments - 1) / 2) * vars.segmentGap)',
        y: 14,
        size: 'vars.segmentSize',
        color:
            'cookTime > 0 && cookTimeTotal > 0 '
            '? (i < ceil(cookTime / cookTimeTotal * vars.segments) '
            '? mix(vars.fill, vars.pulse, '
            '(sin(time / vars.pulseRate + i) + 1) / 2) '
            ': vars.wellColor) '
            ': (burnTime > 0 && '
            'i == mod(floor(time / vars.pulseRate), vars.segments) '
            '? vars.chase : vars.wellColor)',
      ),
      HuiPreviewElement(
        'cell',
        visible: "vars.style != 'blast'",
        x: -20,
        y: -10,
        size: 12,
        color:
            'burnTime > 0 '
            '? palette([vars.flame0, vars.flame1, vars.flame2], '
            'floor(time / vars.pulseRate)) '
            ': vars.idle',
      ),
      HuiPreviewElement(
        'cell',
        visible: "vars.style == 'blast'",
        repeat: HuiPreviewRepeat(count: 3, varName: 'vent'),
        x: '-28 + vent * 8',
        y: -10,
        size: 6,
        color:
            'burnTime > 0 '
            '? palette([vars.flame0, vars.flame1, vars.flame2], '
            'floor(time / vars.pulseRate) + vent) '
            ': vars.idle',
      ),
      HuiPreviewElement(
        'cell',
        visible: "vars.style == 'smoker'",
        repeat: HuiPreviewRepeat(count: 3, varName: 'wisp'),
        x: '-12 + wisp * 10',
        y: '-9 + mod(wisp, 2) * 6',
        size: '8 - wisp',
        color:
            'burnTime > 0 '
            '? alpha(palette([vars.smoke0, vars.smoke1, vars.smoke2], '
            'floor(time / vars.pulseRate) + wisp), 210 - wisp * 45) '
            ': vars.idle',
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -32,
        text:
            "cookTime > 0 && cookTimeTotal > 0 "
            "? vars.stateColor + (occupied(0) "
            "? lang(vars.activeItemKey, readable(item(0)), "
            "round(cookTime * 100 / cookTimeTotal)) "
            ": lang(vars.activeKey, "
            "round(cookTime * 100 / cookTimeTotal))) "
            "+ ' &8' + bar(cookTime, cookTimeTotal, 12, '■', '□') "
            ": (occupied(0) && !occupied(1) "
            "? '&c' + lang('gloss.preview.state.needs_fuel') "
            ": (!occupied(0) ? '&7' + lang('gloss.preview.state.no_input') "
            ": '&7' + lang('gloss.preview.state.waiting')))",
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -46,
        text:
            "(occupied(0) ? '&f' + readable(item(0)) + ' &8×&f' "
            "+ str(count(0)) : '&8Empty input') "
            "+ ' &8• &7Fuel &f' + str(fuelSeconds) + 's' "
            "+ ' &8• &7XP &a' + fixed(max(bankedXp, 0), 1)",
      ),
      HuiPreviewElement(
        'label',
        x: 0,
        y: -59,
        text:
            "(surge.active "
            "? vars.surgeColor + '&lSURGE ×' + fixed(surge.gain, 1) "
            ": select(['&8IDLE', '&7READY', '&fMONITORING'], "
            "floor(time / 10))) + ' &8• &7Slots &f' "
            "+ str(inventory.occupied) + '/' + str(inventory.size)",
      ),
    ],
  );
}

final class _PreviewFurnaceTheme {
  const _PreviewFurnaceTheme({
    required this.panelColor,
    required this.wellColor,
    required this.fill,
    required this.pulse,
    required this.chase,
    required this.idle,
    required this.flame0,
    required this.flame1,
    required this.flame2,
    required this.stateColor,
    required this.surgeColor,
    required this.accent,
  });

  final String panelColor;
  final String wellColor;
  final String fill;
  final String pulse;
  final String chase;
  final String idle;
  final String flame0;
  final String flame1;
  final String flame2;
  final String stateColor;
  final String surgeColor;
  final String accent;
}

const List<_PreviewFurnaceTheme> _previewFurnaceThemes = <_PreviewFurnaceTheme>[
  _PreviewFurnaceTheme(
    panelColor: '#E014111B',
    wellColor: '#FF15151B',
    fill: '#FFF2A535',
    pulse: '#FFFFD978',
    chase: '#FF9A5E22',
    idle: '#FF2A2A33',
    flame0: '#FFE2641E',
    flame1: '#FFF2A535',
    flame2: '#FFF7D14C',
    stateColor: '<#F2A535>',
    surgeColor: '<#FFD978>',
    accent: '#F2A535',
  ),
  _PreviewFurnaceTheme(
    panelColor: '#E0101822',
    wellColor: '#FF101820',
    fill: '#FF43D9FF',
    pulse: '#FFB8F5FF',
    chase: '#FF25799A',
    idle: '#FF202C36',
    flame0: '#FF356BFF',
    flame1: '#FF43D9FF',
    flame2: '#FFB8F5FF',
    stateColor: '<#43D9FF>',
    surgeColor: '<#B8F5FF>',
    accent: '#43D9FF',
  ),
  _PreviewFurnaceTheme(
    panelColor: '#E01C1020',
    wellColor: '#FF1B1020',
    fill: '#FFFF55CC',
    pulse: '#FFFFB8EA',
    chase: '#FF9A357E',
    idle: '#FF302238',
    flame0: '#FFAA35FF',
    flame1: '#FFFF55CC',
    flame2: '#FFFFB8EA',
    stateColor: '<#FF55CC>',
    surgeColor: '<#FFB8EA>',
    accent: '#FF55CC',
  ),
  _PreviewFurnaceTheme(
    panelColor: '#E0101F19',
    wellColor: '#FF102019',
    fill: '#FF55E68A',
    pulse: '#FFB9FFD2',
    chase: '#FF2B8D55',
    idle: '#FF20362A',
    flame0: '#FF31B36A',
    flame1: '#FF55E68A',
    flame2: '#FFB9FFD2',
    stateColor: '<#55E68A>',
    surgeColor: '<#B9FFD2>',
    accent: '#55E68A',
  ),
  // Palmer House: lacquered black panel, curtain reds.
  _PreviewFurnaceTheme(
    panelColor: '#E0140A0E',
    wellColor: '#FF190C12',
    fill: '#FFFF2D4E',
    pulse: '#FFFFB3C4',
    chase: '#FF8C1B2E',
    idle: '#FF2A1620',
    flame0: '#FFB01030',
    flame1: '#FFFF2D4E',
    flame2: '#FFFFB3C4',
    stateColor: '<#FF2D4E>',
    surgeColor: '<#FFB3C4>',
    accent: '#FF2D4E',
  ),
  // Ghostwood: mill green under sodium light.
  _PreviewFurnaceTheme(
    panelColor: '#E00E1A12',
    wellColor: '#FF0F1B14',
    fill: '#FF2F8F5B',
    pulse: '#FFBFF0C8',
    chase: '#FF1C5B39',
    idle: '#FF1C2A22',
    flame0: '#FF1E6B44',
    flame1: '#FF2F8F5B',
    flame2: '#FFBFF0C8',
    stateColor: '<#2F8F5B>',
    surgeColor: '<#BFF0C8>',
    accent: '#2F8F5B',
  ),
  // Great Northern: cold blue snowlight.
  _PreviewFurnaceTheme(
    panelColor: '#E00E1622',
    wellColor: '#FF101A26',
    fill: '#FF3C7ACF',
    pulse: '#FFCFE6FF',
    chase: '#FF244C82',
    idle: '#FF1E2836',
    flame0: '#FF27548F',
    flame1: '#FF3C7ACF',
    flame2: '#FFCFE6FF',
    stateColor: '<#3C7ACF>',
    surgeColor: '<#CFE6FF>',
    accent: '#3C7ACF',
  ),
  // Owl Cave: lamp-oil amber on cave rock.
  _PreviewFurnaceTheme(
    panelColor: '#E0181206',
    wellColor: '#FF1B1509',
    fill: '#FF8A6A2F',
    pulse: '#FFF2D89B',
    chase: '#FF5C451D',
    idle: '#FF2A2418',
    flame0: '#FF6E4F17',
    flame1: '#FF8A6A2F',
    flame2: '#FFF2D89B',
    stateColor: '<#8A6A2F>',
    surgeColor: '<#F2D89B>',
    accent: '#F2D89B',
  ),
];
