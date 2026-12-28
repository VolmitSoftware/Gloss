part of '../validation.dart';

extension _Icons on _Validator {
  void _validateIcon(HuiIcon? icon, String path) {
    if (icon == null) {
      _add(
        HuiSeverity.warning,
        path,
        'No icon: the component renders the built-in magenta/black '
        'missing-icon placeholder',
        fix: 'Pick an icon type for this component',
      );
      return;
    }
    if (icon is HuiEntityIcon && icon.extras.containsKey('style')) {
      _add(
        HuiSeverity.error,
        '$path.style',
        'Entity icons do not accept display-entity style metadata',
        fix: 'Remove style; use entity width and height for its footprint',
      );
    } else {
      _validateIconStyle(icon.style, '$path.style');
    }
    switch (icon) {
      case final HuiTextIcon text:
        if (text.box != null) {
          issues.addAll(validateHologramBox(text.box!, path: '$path.box'));
        }
        _validateText(text.text, '$path.text', refreshTicks: text.refreshTicks);
        final int? refreshTicks = text.refreshTicks;
        if (refreshTicks != null && (refreshTicks < 0 || refreshTicks > 1200)) {
          _add(
            HuiSeverity.error,
            '$path.refreshTicks',
            'Dynamic text refresh must be between 0 and 1200 ticks',
            fix: 'Use 10 for twice-per-second updates, or 0 to disable them',
          );
        }
      case final HuiTextImageIcon image:
        _validateImagePath(image.path, '$path.path');
      case final HuiAnimatedImageIcon animated:
        if (animated.source.isEmpty) {
          _add(
            HuiSeverity.error,
            '$path.source',
            'Animated icon has no frames; the plugin logs the icon failure and '
                'draws the magenta/black missing-icon placeholder',
            fix: 'Add at least one frame image',
          );
        }
        for (int i = 0; i < animated.source.length; i++) {
          _validateImagePath(animated.source[i], '$path.source[$i]');
        }
        if (animated.speed < 2 || animated.speed > 1200) {
          _add(
            HuiSeverity.error,
            '$path.speed',
            'Animated image speed must be between 2 and 1200 ticks',
          );
        }
      case final HuiItemIcon item:
        _validateMaterial(item.item, '$path.item');
      case final HuiBlockIcon block:
        _validateBlock(block, path);
      case final HuiCustomItemIcon custom:
        _validateCustomItem(custom, path);
      case final HuiEntityIcon entity:
        _validateEntity(entity, path);
      case final HuiPlayerHeadIcon head:
        _validatePlayerHead(head, path);
    }
  }

  void _validateIconStyle(HuiIconStyle? style, String path) {
    if (style == null) return;
    if (!huiIconBillboards.contains(style.billboard)) {
      _add(
        HuiSeverity.error,
        '$path.billboard',
        "Unknown billboard mode \"{billboard}\"",
        fix: 'Use fixed, vertical, horizontal or center',
        messageArguments: <String, Object?>{'billboard': style.billboard},
      );
    }
    if (!huiIconTextAlignments.contains(style.textAlignment)) {
      _add(
        HuiSeverity.error,
        '$path.textAlignment',
        "Unknown text alignment \"{textAlignment}\"",
        fix: 'Use center, left or right',
        messageArguments: <String, Object?>{
          'textAlignment': style.textAlignment,
        },
      );
    }
    _validateArgb(style.backgroundArgb, '$path.backgroundArgb');
    if (style.glowColor != null) {
      _validateArgb(style.glowColor!, '$path.glowColor');
    }
    _validateStyleNumber(
      style.textOpacity.toDouble(),
      '$path.textOpacity',
      0,
      255,
    );
    _validateStyleNumber(
      style.lineWidth.toDouble(),
      '$path.lineWidth',
      1,
      16384,
    );
    if ((style.blockLight == null) != (style.skyLight == null)) {
      _add(
        HuiSeverity.error,
        path,
        'blockLight and skyLight must be supplied together',
        fix: 'Set both brightness values, or remove both',
      );
    }
    if (style.blockLight != null) {
      _validateStyleNumber(
        style.blockLight!.toDouble(),
        '$path.blockLight',
        0,
        15,
      );
    }
    if (style.skyLight != null) {
      _validateStyleNumber(style.skyLight!.toDouble(), '$path.skyLight', 0, 15);
    }
    _validateStyleNumber(style.viewRange, '$path.viewRange', 0.01, 64);
    _validateStyleNumber(style.shadowRadius, '$path.shadowRadius', 0, 64);
    _validateStyleNumber(style.shadowStrength, '$path.shadowStrength', 0, 1);
    _validateStyleNumber(style.cullingWidth, '$path.cullingWidth', 0, 4096);
    _validateStyleNumber(style.cullingHeight, '$path.cullingHeight', 0, 4096);
    _validateStyleNumber(style.scaleX, '$path.scaleX', 0.01, 64);
    _validateStyleNumber(style.scaleY, '$path.scaleY', 0.01, 64);
    _validateStyleNumber(style.scaleZ, '$path.scaleZ', 0.01, 64);
  }

  void _validateArgb(String value, String path) {
    if (_argbColorPattern.hasMatch(value)) return;
    _add(
      HuiSeverity.error,
      path,
      'ARGB color must use exactly eight hexadecimal digits',
      fix: 'Use #AARRGGBB, for example #80000000',
    );
  }

  void _validateStyleNumber(
    double value,
    String path,
    double minimum,
    double maximum,
  ) {
    if (value.isFinite && value >= minimum && value <= maximum) return;
    _add(
      HuiSeverity.error,
      path,
      "Display style value must be finite and between {minimum} and {maximum}",
      fix: 'Set a value in the supported range',
      messageArguments: <String, Object?>{
        'minimum': minimum,
        'maximum': maximum,
      },
    );
  }

  /// The editor cannot see the server's plugins, so nothing here except a blank
  /// id is an error: an id it has never heard of may still be perfectly valid.
  void _validateCustomItem(HuiCustomItemIcon icon, String path) {
    final String id = icon.item;
    if (id.trim().isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.item',
        'Custom item id is empty; the plugin logs a warning and draws the '
            'magenta/black missing-icon placeholder',
        fix: 'Enter the id exactly as the provider plugin defines it',
      );
    } else if (id != id.trim()) {
      _add(
        HuiSeverity.warning,
        '$path.item',
        'The id starts or ends with whitespace and is looked up verbatim, so '
            'it will not resolve',
        fix: 'Remove the surrounding whitespace',
      );
    }

    final String provider = icon.provider.trim().toLowerCase();
    if (provider.isNotEmpty &&
        provider != huiAutoItemProvider &&
        !huiCustomItemProviders.contains(provider)) {
      _add(
        HuiSeverity.warning,
        '$path.provider',
        "Unknown item provider \"{provider}\"; Gloss has no adapter for it and the icon will not resolve",
        fix: "Use one of {join}, or auto",
        messageArguments: <String, Object?>{'provider': provider},
        fixArguments: <String, Object?>{
          'join': huiCustomItemProviders.join(", "),
        },
      );
    }

    if (icon.count < 1 || icon.count > huiMaxStackCount) {
      _add(
        HuiSeverity.warning,
        '$path.count',
        "Stack count is outside 1-{huiMaxStackCount}; the plugin turns anything below 1 into 1 and the client cannot draw a larger stack",
        fix: "Use a count between 1 and {huiMaxStackCount}",
        messageArguments: <String, Object?>{
          'huiMaxStackCount': huiMaxStackCount,
        },
        fixArguments: <String, Object?>{'huiMaxStackCount': huiMaxStackCount},
      );
    }

    // Only for an id that is otherwise well formed: a padded id is already
    // reported above, and "re-run the export" would be the wrong advice.
    final HuiCustomItemCatalog? catalog = customItems;
    if (catalog != null &&
        catalog.isNotEmpty &&
        id.isNotEmpty &&
        id == id.trim() &&
        !catalog.contains(icon.provider, id)) {
      _add(
        HuiSeverity.info,
        '$path.item',
        "\"{id}\" is not in the custom item catalog exported from your server; the server is the only thing that can confirm it",
        fix: 'Re-run /gloss item export if you added the item recently',
        messageArguments: <String, Object?>{'id': id},
      );
    }
  }

  void _validateEntity(HuiEntityIcon icon, String path) {
    final String key = icon.entity.trim();
    if (key.isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.entity',
        'Entity type is empty',
        fix: 'Pick a spawnable living entity such as minecraft:parrot',
      );
      _validateEntityDimension(icon.width, '$path.width', 'width');
      _validateEntityDimension(icon.height, '$path.height', 'height');
      return;
    }
    if (key != icon.entity || key != key.toLowerCase()) {
      _add(
        HuiSeverity.error,
        '$path.entity',
        'Entity type must be lowercase with no surrounding whitespace',
        fix: "Use {toLowerCase}",
        fixArguments: <String, Object?>{'toLowerCase': key.toLowerCase()},
      );
    }
    if (!_registryKeyPattern.hasMatch(key)) {
      _add(
        HuiSeverity.error,
        '$path.entity',
        'Entity type must be a lowercase namespaced registry id',
        fix: 'Use an id such as minecraft:parrot',
      );
    } else if (!huiSpawnableLivingEntityTypes.contains(
      key.contains(':') ? key : 'minecraft:$key',
    )) {
      _add(
        HuiSeverity.error,
        '$path.entity',
        'Entity type is not a supported spawnable living entity',
        fix: 'Pick one from the entity browser',
      );
    }
    _validateEntityDimension(icon.width, '$path.width', 'width');
    _validateEntityDimension(icon.height, '$path.height', 'height');
  }

  /// A head resolves in three steps, and each one has its own failure mode:
  /// Gloss answers the viewer tokens itself, the text pipeline answers
  /// everything else with a `%` or `{{` in it, and whatever comes out has to
  /// look like a username before `PlayerHeadService` will spend a request on
  /// it (`PlayerHeadService.java:88-100`). Only the first step is knowable
  /// here, so the middle one is an info and the last one is an error solely
  /// when no placeholder could have changed the string on the way.
  void _validatePlayerHead(HuiPlayerHeadIcon icon, String path) {
    final String source = icon.player;
    final String trimmed = source.trim();
    bool viewerDependent = false;
    if (trimmed.isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.player',
        'Player head has no player name; the plugin throws a menu icon '
            'exception and draws the magenta/black missing-icon placeholder '
            'instead of a head',
        fix: 'Enter a username, or %player_name% for the viewer\'s own head',
      );
    } else {
      if (source != trimmed) {
        _add(
          HuiSeverity.warning,
          '$path.player',
          'The name starts or ends with whitespace; the plugin trims it '
              'before every lookup, so the padding is only stored, never used',
          fix: 'Remove the surrounding whitespace',
        );
      }
      final bool viewerToken = _playerHeadViewerTokens.contains(
        trimmed.toLowerCase().replaceAll(' ', ''),
      );
      final bool placeholder = trimmed.contains('%') || trimmed.contains('{{');
      viewerDependent = viewerToken || placeholder;
      if (viewerToken) {
        // Nothing to say: Gloss answers these three itself, with or without
        // PlaceholderAPI installed.
      } else if (placeholder) {
        _add(
          HuiSeverity.info,
          '$path.player',
          'This name is resolved by the text pipeline, so it needs whatever '
              'provides the placeholder; PlaceholderAPI is optional and an '
              'unresolved token draws the fallback head',
          fix:
              'Use %player_name%, %player% or {{player.name}} for the '
              'viewer\'s own head, which Gloss answers without any plugin',
        );
      } else if (!_minecraftNamePattern.hasMatch(trimmed)) {
        _add(
          HuiSeverity.error,
          '$path.player',
          "\"{trimmed}\" can never resolve: a lookup needs 1 to 16 characters of A-Z, a-z, 0-9 or underscore, so this icon always draws the fallback head",
          fix: 'Use a Minecraft username, or a placeholder that expands to one',
          messageArguments: <String, Object?>{'trimmed': trimmed},
        );
      }
    }

    final int? refreshTicks = icon.refreshTicks;
    if (refreshTicks != null && (refreshTicks < 0 || refreshTicks > 1200)) {
      _add(
        HuiSeverity.error,
        '$path.refreshTicks',
        'Head refresh must be between 0 and 1200 ticks; the plugin throws on '
            'anything else and the whole menu document is rejected',
        fix: 'Use 20 for once a second, or 0 to never re-read the name',
      );
    } else if (refreshTicks == 0 && viewerDependent) {
      _add(
        HuiSeverity.warning,
        '$path.refreshTicks',
        'This name changes per viewer but 0 never re-reads it; the first '
            'render is always a pending lookup, so the head stays the blank '
            'unowned one until something respawns the component',
        fix: 'Use 20, or leave the key off to get the runtime default',
      );
    }
  }

  void _validateBlock(HuiBlockIcon icon, String path) {
    final String key = icon.block;
    if (key.isEmpty) {
      _add(
        HuiSeverity.error,
        '$path.block',
        'Block material is empty',
        fix: 'Pick a block such as minecraft:stone',
      );
      return;
    }
    if (key != key.trim() || key != key.toLowerCase()) {
      _add(
        HuiSeverity.error,
        '$path.block',
        'Block material must be lowercase with no surrounding whitespace',
        fix: "Use {toLowerCase}",
        fixArguments: <String, Object?>{
          'toLowerCase': key.trim().toLowerCase(),
        },
      );
    }
    if (!_registryKeyPattern.hasMatch(key)) {
      _add(
        HuiSeverity.error,
        '$path.block',
        'Block material must be a lowercase registry id',
        fix: 'Use an id such as stone or minecraft:stone',
      );
      return;
    }
    final Set<String>? known = knownMaterials;
    if (known != null && !_inCatalog(key, known)) {
      _add(
        HuiSeverity.error,
        '$path.block',
        "Block material \"{key}\" is not in the material catalog",
        fix: 'Pick a known Bukkit block material',
        messageArguments: <String, Object?>{'key': key},
      );
      return;
    }
    if (!huiIsBlockLikeMaterial(key)) {
      _add(
        HuiSeverity.error,
        '$path.block',
        "Material \"{key}\" is not a block",
        fix: 'Pick a block from the block browser',
        messageArguments: <String, Object?>{'key': key},
      );
    }
  }

  void _validateEntityDimension(double value, String path, String label) {
    if (value.isFinite && value > 0 && value <= 64) return;
    _add(
      HuiSeverity.error,
      path,
      "Entity {label} must be finite, greater than 0, and at most 64 blocks",
      fix: "Set a positive {label} between 0 and 64 blocks",
      messageArguments: <String, Object?>{'label': label},
      fixArguments: <String, Object?>{'label': label},
    );
  }

  void _validateText(String text, String path, {required int? refreshTicks}) {
    final String? particleSpanError = glossParticleTextSyntaxError(text);
    if (particleSpanError != null) {
      _add(
        HuiSeverity.error,
        path,
        'Invalid particle text span: {error}',
        fix: 'Correct the value before exporting.',
        messageArguments: <String, Object?>{'error': particleSpanError},
      );
    }
    if (glossMenuTextNeedsRefresh(text)) {
      final bool frozen = refreshTicks == 0;
      _add(
        HuiSeverity.info,
        path,
        frozen
            ? 'Uses dynamic text: it is rendered when the icon opens and '
                  'then frozen because refreshTicks is 0'
            : 'Uses live functions, expressions or PAPI: it refreshes every '
                  '{ticks} ticks. Native Gloss values do not '
                  'require PlaceholderAPI.',
        fix: null,
        messageArguments: frozen
            ? const <String, Object?>{}
            : <String, Object?>{'ticks': refreshTicks ?? 10},
      );
    }
  }

  void _validateImagePath(String path, String jsonPath) => issues.addAll(
    glossImagePathIssues(
      path,
      jsonPath,
      knownImagePaths: knownImagePaths,
      componentId: _componentId,
    ),
  );

  void _validateMaterial(String material, String path) {
    if (material.isEmpty) {
      _add(
        HuiSeverity.error,
        path,
        'Material key is empty; the icon falls back to the missing-icon '
        'placeholder',
        fix: 'Pick a material such as diamond_sword',
      );
      return;
    }
    if (material != material.toLowerCase()) {
      _add(
        HuiSeverity.error,
        path,
        'Material key must be lowercase: NamespacedKey rejects uppercase, so '
        'the item resolves to null and the icon falls back to the '
        'missing-icon placeholder',
        fix: "Use {toLowerCase}",
        fixArguments: <String, Object?>{'toLowerCase': material.toLowerCase()},
      );
      return;
    }
    if (!_registryKeyPattern.hasMatch(material)) {
      _add(
        HuiSeverity.error,
        path,
        'Material key contains invalid characters',
        fix: 'Use a registry key such as minecraft:diamond_sword',
      );
      return;
    }
    final Set<String>? known = knownMaterials;
    if (known != null && !_inCatalog(material, known)) {
      _add(
        HuiSeverity.warning,
        path,
        "Material \"{material}\" is not in the material catalog; it may still be valid on a newer server",
        fix: 'Double-check the spelling against the item picker',
        messageArguments: <String, Object?>{'material': material},
      );
    }
  }
}
