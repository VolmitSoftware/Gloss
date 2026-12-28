import 'component_motion.dart';
import 'gloss_show.dart';
import 'action_document_validation.dart';
import 'hologram_box_validation.dart';
import '../config/defaults.dart' show validateMenuId;
import '../l10n/hui_localizations.dart';
import '../model/model.dart';
import '../services/catalogs.dart';
import 'canvas_scene.dart' show CanvasOverlap, huiIsBlockLikeMaterial;
import 'gloss_text.dart'
    show
        GlossLineRender,
        glossMenuTextNeedsRefresh,
        glossLineMetricRefs,
        renderGlossLine;
import 'particle_layer_validation.dart';
import 'gloss_particle_text.dart' show glossParticleTextSyntaxError;
import 'server_names.dart';

part 'validation/commands.dart';
part 'validation/icons.dart';
part 'validation/actions.dart';

enum HuiSeverity { error, warning, info }

class HuiIssue {
  final HuiSeverity severity;

  /// Dotted path into the exported JSON, e.g. `components[2].data.icon.text`.
  final String path;
  final String? componentId;
  final String _message;
  final Map<String, Object?> messageArguments;
  final String? _pluralKey;
  final int? _pluralCount;
  final String? _zeroMessage;
  final String? _oneMessage;
  final String? _twoMessage;
  final String? _fewMessage;
  final String? _manyMessage;

  /// Short suggested remedy, shown as help text next to the issue.
  final String? _fix;
  final Map<String, Object?> fixArguments;

  const HuiIssue({
    required this.severity,
    required this.path,
    required this._message,
    this.messageArguments = const <String, Object?>{},
    this.componentId,
    this._fix,
    this.fixArguments = const <String, Object?>{},
  }) : _pluralKey = null,
       _pluralCount = null,
       _zeroMessage = null,
       _oneMessage = null,
       _twoMessage = null,
       _fewMessage = null,
       _manyMessage = null;

  const HuiIssue.plural({
    required this.severity,
    required this.path,
    required String this._pluralKey,
    required int count,
    required String oneEnglish,
    required String otherEnglish,
    String? zeroEnglish,
    String? twoEnglish,
    String? fewEnglish,
    String? manyEnglish,
    this.messageArguments = const <String, Object?>{},
    this.componentId,
    this._fix,
    this.fixArguments = const <String, Object?>{},
  }) : _message = otherEnglish,
       _pluralCount = count,
       _zeroMessage = zeroEnglish,
       _oneMessage = oneEnglish,
       _twoMessage = twoEnglish,
       _fewMessage = fewEnglish,
       _manyMessage = manyEnglish;

  String get message {
    final String? pluralKey = _pluralKey;
    final int? pluralCount = _pluralCount;
    final String? oneMessage = _oneMessage;
    if (pluralKey == null || pluralCount == null || oneMessage == null) {
      return huiText(_message, messageArguments);
    }
    return huiPlural(
      pluralKey,
      pluralCount,
      oneEnglish: oneMessage,
      otherEnglish: _message,
      zeroEnglish: _zeroMessage,
      twoEnglish: _twoMessage,
      fewEnglish: _fewMessage,
      manyEnglish: _manyMessage,
      arguments: messageArguments,
    );
  }

  String? get fix => _fix == null ? null : huiText(_fix, fixArguments);

  @override
  String toString() => '${severity.name.toUpperCase()} $path: $message';
}

/// The one document-level note every Gloss content kind shares: which
/// `|metric.<key>|` references its text carries.
///
/// Informational, never a warning — a key the editor cannot resolve is not an
/// authoring mistake. `IntegrationBridgeService` registers one function per key
/// another Volmit plugin publishes, and the editor has no bridge, so the token
/// renders as a chip here and as `MetricFormat.compact` of the last sample in
/// game. Returns null when [texts] reference no metrics.
///
/// Lives here rather than in `gloss_text.dart` because it builds a [HuiIssue];
/// every Gloss validator already imports this library for that type.
HuiIssue? glossMetricInfo(Iterable<String> texts, {String path = r'$'}) {
  final List<String> keys = <String>[];
  for (final String text in texts) {
    for (final String key in glossLineMetricRefs(text)) {
      if (!keys.contains(key)) keys.add(key);
    }
  }
  if (keys.isEmpty) return null;
  return HuiIssue.plural(
    severity: HuiSeverity.info,
    path: path,
    pluralKey: 'validation.integration_metrics',
    count: keys.length,
    oneEnglish:
        'Reads the metric {keys} from other Volmit plugins through the '
        'integration bridge. The editor has no bridge, so it previews as '
        'its token; in game it is empty until the first sample lands.',
    otherEnglish:
        'Reads {count} metrics {keys} from other Volmit plugins through the '
        'integration bridge. The editor has no bridge, so each one previews '
        'as its token; in game it is empty until the first sample lands.',
    messageArguments: <String, Object?>{'keys': keys.join(', ')},
    fix:
        'Nothing to fix if the publishing plugin is installed. Check the key '
        'spelling if it stays blank in game.',
  );
}

List<HuiIssue> validateIconDisplayStyle(
  HuiIconStyle style, {
  String path = 'style',
}) {
  final _Validator validator = _Validator();
  validator._validateIconStyle(style, path);
  return validator.issues;
}

List<HuiIssue> glossTextExpressionIssues(
  Iterable<({String path, String text})> fields, {
  bool playerBacked = true,
}) {
  final List<HuiIssue> issues = <HuiIssue>[];
  for (final ({String path, String text}) field in fields) {
    final GlossLineRender rendered = renderGlossLine(
      field.text,
      expressionSamples: glossServerNames,
    );
    for (final String error in rendered.expressionErrors) {
      issues.add(
        HuiIssue(
          severity: HuiSeverity.warning,
          path: field.path,
          message: "This Gloss expression cannot run: {error}. The raw {{ ... }} code stays visible in game.",
          messageArguments: <String, Object?>{'error': error},
          fix: 'Correct the expression syntax, function, variable, or type.',
        ),
      );
    }
    if (!playerBacked &&
        rendered.expressions.any(
          (String source) => const <String>[
            'papi(',
            'papiNumber(',
            'player.',
            'viewer.',
            'subject.',
            'source.',
          ].any(source.contains),
        )) {
      issues.add(
        HuiIssue(
          severity: HuiSeverity.warning,
          path: field.path,
          message:
              'This expression needs a player, but a server-list MOTD is '
              'chosen before any player exists. It cannot read PAPI, player '
              'state, or the client\'s current ping.',
          fix:
              'Use time, static text, animations, server values, or metrics '
              'in MOTDs; keep player expressions on player-backed surfaces.',
        ),
      );
    }
  }
  return issues;
}

/// Semantic validation against the Java parser's real behaviour. Catalog sets
/// are optional: when omitted, catalog membership is not checked.
///
/// [overlaps] carries intersecting clickable hitbox pairs from an already
/// resolved scene, because overlap is a geometry question the validator has no
/// business re-deriving. The store passes the pairs from a uiScale-1 scene;
/// omitting them simply skips the overlap rule.
List<HuiIssue> validateHuiMenu(
  HuiMenu menu, {
  Set<String>? knownImagePaths,
  Set<String>? knownMaterials,
  Set<String>? knownSounds,
  HuiCustomItemCatalog? customItems,
  List<CanvasOverlap> overlaps = const <CanvasOverlap>[],
}) {
  final _Validator validator = _Validator(
    knownImagePaths: knownImagePaths,
    knownMaterials: knownMaterials,
    knownSounds: knownSounds,
    customItems: customItems,
    overlaps: overlaps,
  );
  validator.validateMenu(menu);
  return validator.issues;
}

final RegExp _idPattern = RegExp(r'^[A-Za-z0-9_.-]+$');
final RegExp _registryKeyPattern = RegExp(r'^([a-z0-9_.-]+:)?[a-z0-9_./-]+$');
final RegExp _worldKeyPattern = RegExp(r'^[a-z0-9._-]+:[a-z0-9/._-]+$');
final RegExp _proxyServerPattern = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$');
final RegExp _argbColorPattern = RegExp(r'^#[0-9A-Fa-f]{8}$');

/// Everything Mojang could have issued as a username: 1 to 16 characters of
/// `[A-Za-z0-9_]` and nothing else (`PlayerHeadService.java:88-100`). Anything
/// that fails this is answered UNKNOWN without a request.
final RegExp _minecraftNamePattern = RegExp(r'^[A-Za-z0-9_]{1,16}$');

/// The three tokens Gloss resolves to the viewer itself, already normalized
/// the way `PlayerHeadMenuIcon.isViewerToken` does it — lowercased with spaces
/// stripped (`PlayerHeadMenuIcon.java:90-95`).
const Set<String> _playerHeadViewerTokens = <String>{
  '%player_name%',
  '%player%',
  '{{player.name}}',
};

/// The rules every field that names a file under `plugins/Gloss/images/`
/// shares. The path is resolved against that one folder, so anything that
/// could point outside it is refused, and a path the image library does not
/// hold is called out because the exported zip will not carry it.
///
/// [blankIsEmptyError] is for the fields that require an image; a field where
/// blank means "no image" passes false and gets no issues for an empty path.
List<HuiIssue> glossImagePathIssues(
  String path,
  String jsonPath, {
  Set<String>? knownImagePaths,
  String? componentId,
  bool blankIsEmptyError = true,
}) {
  final List<HuiIssue> issues = <HuiIssue>[];
  if (path.trim().isEmpty) {
    if (blankIsEmptyError) {
      issues.add(
        HuiIssue(
          severity: HuiSeverity.error,
          path: jsonPath,
          message: 'Image path is empty',
          componentId: componentId,
          fix: 'Pick an image from the library',
        ),
      );
    }
    return issues;
  }
  if (path.startsWith('/')) {
    issues.add(
      HuiIssue(
        severity: HuiSeverity.error,
        path: jsonPath,
        message:
            'Image path must not start with "/": it is resolved relative to '
            'plugins/Gloss/images/',
        componentId: componentId,
        fix: 'Drop the leading slash',
      ),
    );
  }
  if (path.contains(':')) {
    issues.add(
      HuiIssue(
        severity: HuiSeverity.error,
        path: jsonPath,
        message: 'Image path must not contain ":"',
        componentId: componentId,
        fix: 'Use a path relative to plugins/Gloss/images/',
      ),
    );
  }
  if (path.contains('..')) {
    issues.add(
      HuiIssue(
        severity: HuiSeverity.error,
        path: jsonPath,
        message: 'Image path must not contain ".."',
        componentId: componentId,
        fix: 'Use a path relative to plugins/Gloss/images/',
      ),
    );
  }
  if (path.contains(r'\')) {
    issues.add(
      HuiIssue(
        severity: HuiSeverity.error,
        path: jsonPath,
        message: r'Image path must not contain "\"',
        componentId: componentId,
        fix: 'Use forward slashes',
      ),
    );
  }
  if (path.length > 256) {
    issues.add(
      HuiIssue(
        severity: HuiSeverity.error,
        path: jsonPath,
        message: 'Image path is longer than 256 characters',
        componentId: componentId,
        fix: 'Rename the image to something shorter',
      ),
    );
  }
  final Set<String>? known = knownImagePaths;
  if (known != null && !known.contains(path)) {
    issues.add(
      HuiIssue(
        severity: HuiSeverity.info,
        path: jsonPath,
        message: 'Image "{path}" is not in the image library; make sure it exists in plugins/Gloss/images/',
        messageArguments: <String, Object?>{'path': path},
        componentId: componentId,
        fix: 'Upload the image so it ships with the exported zip',
      ),
    );
  }
  return issues;
}

class _Validator {
  _Validator({
    this.knownImagePaths,
    this.knownMaterials,
    this.knownSounds,
    this.customItems,
    this.overlaps = const <CanvasOverlap>[],
  });

  final Set<String>? knownImagePaths;
  final Set<String>? knownMaterials;
  final Set<String>? knownSounds;
  final HuiCustomItemCatalog? customItems;

  /// Intersecting clickable hitboxes, resolved by the caller's scene.
  final List<CanvasOverlap> overlaps;
  final List<HuiIssue> issues = <HuiIssue>[];

  String? _componentId;

  void _add(
    HuiSeverity severity,
    String path,
    String message, {
    String? fix,
    Map<String, Object?> messageArguments = const <String, Object?>{},
    Map<String, Object?> fixArguments = const <String, Object?>{},
  }) {
    issues.add(
      HuiIssue(
        severity: severity,
        path: path,
        message: message,
        messageArguments: messageArguments,
        componentId: _componentId,
        fix: fix,
        fixArguments: fixArguments,
      ),
    );
  }

  void validateMenu(HuiMenu menu) {
    issues.addAll(validateActionDocument(menu.toJson()));
    issues.addAll(validateGlossShow(menu.extras['show'], path: 'show'));
    issues.addAll(validateParticleLayers(menu.particleLayers));
    if (menu.absentKeys.contains('offset')) {
      _add(
        HuiSeverity.info,
        'offset',
        'The imported file had no menu offset, which the plugin NPEs on. It '
            'was defaulted to [0, 0, 0] (the player\'s feet) and the export '
            'now writes it explicitly',
        fix: 'Set an offset such as [0, 1.7, 2.5]',
      );
    }
    if (menu.absentKeys.contains('components')) {
      _add(
        HuiSeverity.info,
        'components',
        'The imported file had no components list, which the plugin NPEs on. '
            'It was defaulted to an empty list',
        fix: 'Add the components this menu should show',
      );
    }
    if (menu.components.isEmpty) {
      _add(
        HuiSeverity.warning,
        'components',
        'The menu has no components, so it opens as an empty hologram',
        fix: 'Add at least one component',
      );
    }

    _validateFiniteVector(menu.offset, 'offset', 'Menu offset');

    final double? maxDistance = menu.maxDistance;
    if (maxDistance != null && !maxDistance.isFinite) {
      _add(
        HuiSeverity.error,
        'maxDistance',
        'maxDistance must be a finite number',
        fix: 'Use a finite distance, or clear it for unlimited',
      );
    } else if (maxDistance != null &&
        (maxDistance < 0 || maxDistance > huiMaxDistanceCeiling)) {
      _add(
        HuiSeverity.warning,
        'maxDistance',
        'maxDistance is outside [0, 6e7] and will be clamped by the plugin',
        fix: 'Use a value between 0 and 60000000, or clear it for unlimited',
      );
    }

    // `MenuDefinitionData` has no name field, and `ConfigManager.registerMenu`
    // keys the registry by the file base name before overwriting the parsed id
    // (`ConfigManager.java:157,214`). The key survives export as an extra, so
    // the note is about expectations, not about data loss.
    if (menu.extras.containsKey('name')) {
      _add(
        HuiSeverity.info,
        'name',
        'Gloss has no menu "name" field: the menu id is the file base name. '
            'The key is preserved on export but ignored in-game',
        fix: 'Rename the exported file to change the menu id',
      );
    }

    final Set<String> seen = <String>{};
    for (int i = 0; i < menu.components.length; i++) {
      final HuiComponent component = menu.components[i];
      _componentId = component.id.isEmpty ? null : component.id;
      _validateComponent(component, 'components[$i]', seen);
    }
    final Set<String> variantIds = <String>{};
    if (menu.variants.length > 32) {
      _add(
        HuiSeverity.error,
        'variants',
        'A menu supports at most 32 variants',
      );
    }
    for (int index = 0; index < menu.variants.length; index++) {
      final HuiMenuVariant variant = menu.variants[index];
      final String path = 'variants[$index]';
      if (variant.id.trim().isEmpty || !variantIds.add(variant.id)) {
        _add(
          HuiSeverity.error,
          '$path.id',
          'Use a unique, nonempty variant id',
        );
      }
      if (variant.when == null) {
        _add(HuiSeverity.error, '$path.when', 'A variant requires a condition');
      }
      issues.addAll(validateGlossShow(variant.when, path: '$path.when'));
      final Set<String> componentIds = <String>{};
      for (int item = 0; item < variant.components.length; item++) {
        final HuiComponent component = variant.components[item];
        _componentId = component.id;
        _validateComponent(component, '$path.components[$item]', componentIds);
      }
    }
    _componentId = null;
    _validateOverlaps(menu);
  }

  /// One issue per pair, anchored on the first component: nearest-hit
  /// arbitration can hide the farther clickable across their shared region.
  void _validateOverlaps(HuiMenu menu) {
    for (final CanvasOverlap overlap in overlaps) {
      final int index = menu.indexOfComponent(overlap.firstId);
      // A stale pair from a scene built before the last edit names a component
      // that is gone; reporting a path that does not exist is worse than
      // reporting nothing.
      if (index < 0 || menu.indexOfComponent(overlap.secondId) < 0) continue;
      _componentId = overlap.firstId;
      _add(
        HuiSeverity.warning,
        'components[$index]',
        "Hitbox overlaps \"{secondId}\": only the nearest component fires, so one can hide the other across this region",
        fix: 'Move or shrink one of them, or make one a decoration',
        messageArguments: <String, Object?>{'secondId': overlap.secondId},
      );
    }
    _componentId = null;
  }

  void _validateComponent(
    HuiComponent component,
    String path,
    Set<String> seen,
  ) {
    issues.addAll(
      validateGlossShow(
        component.extras['show'],
        path: '$path.show',
        componentId: component.id,
      ),
    );
    issues.addAll(
      validateComponentMotion(
        component.extras['motion'],
        path: '$path.motion',
        componentId: component.id,
      ),
    );
    if (component.absentKeys.contains('offset')) {
      _add(
        HuiSeverity.info,
        '$path.offset',
        'The imported file gave this component no offset, which the plugin '
            'NPEs on. It was defaulted to the menu center',
        fix: 'Position the component on the canvas or in the inspector',
      );
    }
    _validateFiniteVector(component.offset, '$path.offset', 'Component offset');

    final String id = component.id;
    if (id.isEmpty) {
      _add(
        HuiSeverity.warning,
        '$path.id',
        'Component has no id, so the Java API cannot address it',
        fix: 'Give the component a short id like "buy-button"',
      );
    } else {
      if (!_idPattern.hasMatch(id)) {
        _add(
          HuiSeverity.warning,
          '$path.id',
          'Component id contains invalid characters; the Java API sanitizes to '
              '[A-Za-z0-9_.-]',
          fix: 'Use only letters, digits, underscore, dot and hyphen',
        );
      }
      if (id.length > 64) {
        _add(
          HuiSeverity.warning,
          '$path.id',
          'Component id is longer than 64 characters and the Java API '
              'truncates it',
          fix: 'Shorten the id to 64 characters or fewer',
        );
      }
      if (!seen.add(id)) {
        _add(
          HuiSeverity.warning,
          '$path.id',
          "Duplicate component id \"{id}\": the plugin keeps the first component and ignores later duplicates",
          fix: 'Rename this component to a unique id',
          messageArguments: <String, Object?>{'id': id},
        );
      }
    }

    switch (component.data) {
      case HuiRuntimeComponentData():
        break;

      case final HuiButtonData data:
        _validateHighlight(data.highlightModifier, '$path.data');
        _validateHoverDuration(data.hoverDurationTicks, '$path.data');
        _validateHitbox(data.hitbox, '$path.data.hitbox');
        _validateIcon(data.icon, '$path.data.icon');
        _validateActions(data.actions, '$path.data.actions');
      case final HuiDecorationData data:
        _validateIcon(data.icon, '$path.data.icon');
      case final HuiToggleData data:
        _validateHighlight(data.highlightModifier, '$path.data');
        _validateHoverDuration(data.hoverDurationTicks, '$path.data');
        _validateHitbox(data.hitbox, '$path.data.hitbox');
        if (data.condition.trim().isEmpty) {
          _add(
            HuiSeverity.error,
            '$path.data.condition',
            'Toggle condition is empty, so it can only ever match an empty '
                'expected value and the toggle is stuck in one state',
            fix: 'Set a placeholder like %essentials_fly% or a literal string',
          );
        }
        if (data.expectedValue.trim().isEmpty) {
          _add(
            HuiSeverity.error,
            '$path.data.expectedValue',
            'Toggle expectedValue is empty, so only an empty condition result '
                'matches and the toggle is stuck in one state',
            fix: 'Set the value the condition is compared against, e.g. "true"',
          );
        }
        _validateIcon(data.trueIcon, '$path.data.trueIcon');
        _validateIcon(data.falseIcon, '$path.data.falseIcon');
        _validateActions(data.trueActions, '$path.data.trueActions');
        _validateActions(data.falseActions, '$path.data.falseActions');
    }
  }

  void _validateHighlight(double value, String path) {
    if (!value.isFinite) {
      _add(
        HuiSeverity.error,
        '$path.highlightModifier',
        'highlightModifier must be a finite number',
        fix: 'Use a finite value between 0 and 1 (0.05 is typical)',
      );
    } else if (value < 0 || value > 1) {
      _add(
        HuiSeverity.warning,
        '$path.highlightModifier',
        'highlightModifier is outside 0..1 and a value read from a file is '
            'used verbatim - the API clamp never sees it. It is a distance in '
            'blocks along the plane normal, so large values push the icon '
            'through the player and negative ones push it away',
        fix: 'Use a value between 0 and 1 (0.05 is typical)',
      );
    }
  }

  void _validateHoverDuration(int value, String path) {
    if (value < 0 || value > 40) {
      _add(
        HuiSeverity.error,
        '$path.hoverDurationTicks',
        'hoverDurationTicks must be between 0 and 40',
        fix: 'Use 4 ticks for the runtime default, or 0 for an instant hover',
      );
    }
  }

  void _validateFiniteVector(Vec3 value, String path, String label) {
    if (!value.x.isFinite || !value.y.isFinite || !value.z.isFinite) {
      _add(
        HuiSeverity.error,
        path,
        "{label} components must be finite numbers",
        fix: 'Set finite right, up and forward offsets',
        messageArguments: <String, Object?>{'label': label},
      );
    }
  }

  void _validateHitbox(HuiHitbox? hitbox, String path) {
    if (hitbox == null) return;
    if ((hitbox.width == null) != (hitbox.height == null)) {
      _add(
        HuiSeverity.error,
        path,
        'Custom hitbox width and height must be supplied together',
        fix: 'Set both dimensions, or switch back to automatic size',
      );
    }
    final double? width = hitbox.width;
    if (width != null && (!width.isFinite || width <= 0)) {
      _add(
        HuiSeverity.error,
        '$path.width',
        'Custom hitbox width must be finite and greater than zero',
        fix: 'Set a positive width in blocks, or switch back to automatic',
      );
    }
    final double? height = hitbox.height;
    if (height != null && (!height.isFinite || height <= 0)) {
      _add(
        HuiSeverity.error,
        '$path.height',
        'Custom hitbox height must be finite and greater than zero',
        fix: 'Set a positive height in blocks, or switch back to automatic',
      );
    }
    if (!hitbox.offset.x.isFinite ||
        !hitbox.offset.y.isFinite ||
        !hitbox.offset.z.isFinite) {
      _add(
        HuiSeverity.error,
        '$path.offset',
        'Hitbox offset components must be finite numbers',
        fix: 'Set finite right, up and forward offsets',
      );
    }
  }
}

HuiIssue? runtimeRangeIssue(String path, num value, num minimum, num maximum) {
  if (value.isFinite && value >= minimum && value <= maximum) return null;
  return HuiIssue(
    severity: HuiSeverity.warning,
    path: path,
    message:
        'Gloss clamps {value} to the supported {minimum}..{maximum} range.',
    messageArguments: <String, Object?>{
      'value': value,
      'minimum': minimum,
      'maximum': maximum,
    },
    fix: 'Choose a value inside the runtime range.',
  );
}
