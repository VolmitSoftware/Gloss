part of '../preview_sim.dart';

/// Every simulated category, in the order a picker should list them.
///
/// These are editor-facing names. The plugin has one `inventory` category for
/// any plain container; the editor splits it into the targets an author picks
/// between (a chest, an ender chest, a minecart entity), which all publish the
/// same variables.
const List<String> previewSimCategories = <String>[
  'chest',
  'furnace',
  'poweredMinecart',
  'brewing',
  'beehive',
  'cauldron',
  'jukebox',
  'enderChest',
  'entity',
  'statics',
];

/// The catalog groups each simulated category publishes, mirroring
/// `PreviewStateAdapters.sample`: the universal group always, the inventory
/// group whenever the target has an inventory, and the group named by the
/// category itself.
const Map<String, List<String>> previewSimCategoryGroups =
    <String, List<String>>{
      'chest': <String>['universal', 'inventory'],
      'furnace': <String>['universal', 'inventory', 'furnace'],
      'poweredMinecart': <String>['universal', 'poweredMinecart'],
      'brewing': <String>['universal', 'inventory', 'brewing'],
      'beehive': <String>['universal', 'beehive'],
      'cauldron': <String>['universal', 'cauldron'],
      'jukebox': <String>['universal', 'inventory', 'jukebox'],
      'enderChest': <String>['universal', 'inventory'],
      'entity': <String>['universal', 'inventory'],
      'statics': <String>['universal'],
    };

/// The variable names each catalog group carries, in catalog order. Pinned
/// against the shipped catalog file by the sync gate; this is the sim's own
/// declaration of what it publishes, so an extra or missing name fails there.
const Map<String, List<String>> previewSimGroupVariables =
    <String, List<String>>{
      'universal': <String>[
        'time',
        'world.name',
        'world.time',
        'blockType',
        'customName',
        'world.displayName',
        'world.environmentName',
        'blockTypeName',
        'entityTypeName',
      ],
      'inventory': <String>['inventory.size', 'inventory.occupied'],
      'furnace': <String>[
        'cookTime',
        'cookTimeTotal',
        'burnTime',
        'fuelSeconds',
        'bankedXp',
        'lit',
        'surge.active',
        'surge.gain',
      ],
      'brewing': <String>[
        'brewTime',
        'brewTotal',
        'fuelLevel',
        'maxFuel',
        'surge.active',
        'surge.gain',
      ],
      'beehive': <String>['bees', 'maxBees', 'honey', 'maxHoney'],
      'cauldron': <String>['level', 'maxLevel', 'fluid'],
      'jukebox': <String>['playing', 'record'],
      'poweredMinecart': <String>['fuelTicks', 'fuelSeconds', 'powered'],
    };

/// Gloss's shared text-expression variables, evaluated after document vars
/// and the preview target snapshot. Kept in the same order as the shipped
/// catalog so inspector suggestions and the simulator stay deterministic.
const List<String> previewStandardVariableNames = <String>[
  'time.ms',
  'time.seconds',
  'time.ticks',
  'server.online',
  'server.maxPlayers',
  'server.tps',
  'player.name',
  'player.displayName',
  'player.username',
  'player.ping',
  'player.health',
  'player.level',
  'player.bedrock',
];

/// [PreviewSim.variableNames] without needing a live instance: which names a
/// category publishes never depends on any simulated state, only on the
/// category name itself, so this is a pure function of [category] rather than
/// a getter that requires constructing a whole [PreviewSim] (which allocates
/// its default sample state — slot item lists included — just to answer a
/// question the category string alone already answers). Callers that only
/// need this list, such as the inspector's per-field "not published by this
/// category" hint, should call this directly instead of allocating an
/// instance solely to read it off.
List<String> previewCategoryVariableNames(String category) => <String>[
  for (final String group
      in previewSimCategoryGroups[category] ?? const <String>['universal'])
    ...previewSimGroupVariables[group] ?? const <String>[],
  ...previewStandardVariableNames,
];

/// Every published variable whose value [PreviewSim.tick] moves.
///
/// The editor's clock is gated on whether a document reads one of these: a card
/// built only from `inventory.size` and `blockType` is the same picture every
/// tick, and repainting it twenty times a second is pure waste. Declared beside
/// [PreviewSim.tick] rather than beside the surface that reads it so the two
/// cannot drift; `preview_sim_test.dart` ticks every category and asserts that
/// nothing outside this set moved.
const Set<String> previewTickVaryingVariables = <String>{
  'time',
  'world.time',
  'time.ms',
  'time.seconds',
  'time.ticks',
  // furnace: `advance`d by tick, plus the two values derived from `burnTime`.
  'cookTime',
  'burnTime',
  'fuelSeconds',
  'lit',
  'fuelTicks',
  'powered',
  // brewing.
  'brewTime',
  'fuelLevel',
  // beehive.
  'honey',
};

/// Seconds of gained progress a surge reports when the panel toggles one on
/// without naming a value. `TimeFlowTracker` produces fractional seconds, and
/// the shipped furnace document formats anything non-integral through
/// `fixed(surge.gain, 1)`, so the default exercises that branch.
const double previewSimDefaultSurgeGain = 1.5;

/// Ticks between two honey-level steps in a simulated hive. Vanilla fills a
/// hive far more slowly; this is fast enough to watch in the editor.
const int previewSimHoneyPeriod = 600;

const int _ticksPerSecond = 20;
const String _varsPrefix = 'vars.';
const String _langArgPrefix = 'arg';

/// One sample stack in a simulated inventory, sparse by slot.
class SimSlotItem {
  const SimSlotItem(this.slot, this.material, this.count);

  final int slot;

  /// Enum-style material id, exactly what `item(slot)` returns: `IRON_ORE`.
  final String material;

  final int count;

  /// The plugin's `PreviewStateAdapters.empty` rule.
  bool get isEmpty => count < 1 || material.isEmpty || material == 'AIR';

  @override
  String toString() => 'SimSlotItem($slot, $material x$count)';
}

/// The lang-key prefix HoloUI shipped before the Gloss merger renamed the
/// preview keys to [kPreviewLangPrefix]. Gloss's importer rewrites these on
/// import; the editor resolves them for display and warns in validation.
const String kLegacyPreviewLangPrefix = 'holoui.preview.';

/// The current preview lang-key prefix, matching `GlossMessages.java`.
const String kPreviewLangPrefix = 'gloss.preview.';

/// The `gloss.preview.*` twin of a legacy `holoui.preview.*` id, or null when
/// [key] does not carry the legacy prefix.
String? previewRenamedLangKey(String key) =>
    key.startsWith(kLegacyPreviewLangPrefix)
    ? '$kPreviewLangPrefix${key.substring(kLegacyPreviewLangPrefix.length)}'
    : null;
