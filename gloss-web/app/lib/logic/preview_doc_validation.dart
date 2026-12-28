/// Structural parse-check for an imported container-preview document.
///
/// This is deliberately narrower than the semantic validation a later task
/// adds (required fields per element type, repeat caps, match sanity,
/// mirroring the Java parser's hard-fail rules): it only runs every raw
/// expression-string field through [parsePreviewExpr] and reports a syntax
/// failure, exactly the way the import dialog already treats menu validation
/// issues — informational, never blocking. A document whose JSON itself does
/// not parse is rejected before this ever runs; a document that parses but
/// carries a broken expression is still imported, because an editor that
/// refuses to open a slightly-broken document can't be used to fix it.
///
/// DOM-free: pure logic, runs on the VM under `dart test`.
library;

import 'cards/card_targets.dart';
import 'preview_card_scene.dart' show buildCardScene;
import 'preview_expr.dart';
import 'particle_layer_validation.dart';
import 'preview_expr_functions.dart' show previewStandardFunctionNames;
import 'preview_sim.dart'
    show
        PreviewLangCatalog,
        kLegacyPreviewLangPrefix,
        previewRenamedLangKey,
        previewSimGroupVariables,
        previewStandardVariableNames;
import 'preview_sim_controls.dart' show PreviewSimController;
import 'preview_variant_resolver.dart' show previewMatchesGlob;
import 'validation.dart';
import 'hologram_box_validation.dart';
import '../model/particle_layer.dart';
import '../model/preview_doc.dart';

part 'expr/names.dart';

/// Semantic validation of [doc] against the Java parser's real rules
/// (`PreviewDocumentParserTest`), reported as [HuiIssue]s rather than thrown.
///
/// This is deliberately non-blocking, unlike the parser it mirrors: the
/// editor must still be able to open and keep editing a document the plugin
/// would refuse to load, which is why every rule below is a severity flag
/// rather than an exception. A rule the plugin hard-fails on is reported as
/// [HuiSeverity.error]; one it logs a warning for and still compiles is
/// [HuiSeverity.warning]; a rule that is purely an editor convenience (a glob
/// that currently matches nothing, a document that will never be selected for
/// anything) is [HuiSeverity.info].
///
/// [knownMaterials] and [knownEntityTypes] are optional catalogs: membership
/// and glob-match checks against them are skipped for whichever one is
/// omitted or empty, exactly like [validateHuiMenu]'s own catalog parameters.
List<HuiIssue> validatePreviewDoc(
  HuiPreviewDoc doc, {
  Set<String>? knownMaterials,
  Set<String>? knownEntityTypes,
}) {
  final List<HuiIssue> issues = <HuiIssue>[
    ?runtimeRangeIssue(r'$.scale', doc.scale, 0.25, 4),
    ?runtimeRangeIssue(r'$.viewDistance', doc.viewDistance, 1, 24),
    ?runtimeRangeIssue(
      r'$.contentRefreshTicks',
      doc.contentRefreshTicks ?? 4,
      1,
      1200,
    ),
    ?runtimeRangeIssue(
      r'$.accessCheckTicks',
      doc.accessCheckTicks ?? 10,
      1,
      1200,
    ),
    ...validateParticleLayers(doc.particleLayers),
    ..._lostTargets(doc),
  ];

  void add(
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
        fix: fix,
        fixArguments: fixArguments,
      ),
    );
  }

  final Set<String> declaredVars = previewDeclaredVars(doc);

  void warnLegacyLangKey(String value, String path) {
    if (!value.startsWith(kLegacyPreviewLangPrefix)) return;
    add(
      HuiSeverity.warning,
      path,
      "Lang key \"{value}\" uses the legacy \"{kLegacyPreviewLangPrefix}\" prefix, renamed in Gloss; imported docs are rewritten on import.",
      fix: "Use \"{previewRenamedLangKey}\".",
      messageArguments: <String, Object?>{
        'value': value,
        'kLegacyPreviewLangPrefix': kLegacyPreviewLangPrefix,
      },
      fixArguments: <String, Object?>{
        'previewRenamedLangKey': previewRenamedLangKey(value),
      },
    );
  }

  /// Parses [raw] (when it is an expression string) and checks every
  /// variable reference plus, when the whole expression is constant, that it
  /// evaluates cleanly (catching a constant division by zero, for instance).
  /// A `num`/`bool` constant has nothing to check and is a no-op.
  void checkExpr(
    Object? raw,
    String path,
    Set<String> scope, {
    bool requireBoolean = false,
  }) {
    if (raw is! String) {
      if (requireBoolean && raw != null && raw is! bool) {
        add(
          HuiSeverity.error,
          path,
          '{field}: must be a boolean or a string expression',
          messageArguments: <String, Object?>{'field': path},
        );
      }
      return;
    }
    final PExpr expr;
    try {
      expr = parsePreviewExpr(raw);
    } on PExprException catch (e) {
      if (e.position == previewNoPosition) {
        add(
          HuiSeverity.error,
          path,
          e.englishMessage,
          messageArguments: e.arguments,
        );
      } else {
        add(
          HuiSeverity.error,
          path,
          '{message} at character {position}',
          messageArguments: <String, Object?>{
            'message': e.localizedMessageArgument,
            'position': e.position,
          },
        );
      }
      return;
    }
    previewCollectVarRefs(expr, (String name) {
      final PreviewVarProblem? problem = previewCheckVariableName(
        name,
        declaredVars: declaredVars,
        scope: scope,
      );
      if (problem != null) {
        add(
          problem.severity,
          path,
          problem.message,
          messageArguments: problem.messageArguments,
        );
      }
    });
    _previewCollectStrLiterals(expr, (String value) {
      warnLegacyLangKey(value, path);
    });
    if (previewIsConstantExpr(expr)) {
      try {
        if (requireBoolean) {
          evalBool(expr, _previewEmptyScope);
        } else {
          evalPreviewExpr(expr, _previewEmptyScope);
        }
      } on PExprException catch (e) {
        add(
          HuiSeverity.error,
          path,
          e.englishMessage,
          messageArguments: e.arguments,
        );
      }
    }
  }

  void checkVarsMap(Map<String, dynamic> vars, String pathPrefix) {
    vars.forEach((String key, dynamic value) {
      if (value is num || value is bool) return;
      final String path = '$pathPrefix.$key';
      if (value is String) {
        warnLegacyLangKey(value, path);
        if (!value.startsWith('#')) return;
        try {
          final PExpr expr = parsePreviewExpr(value);
          if (expr is! PNum) {
            add(
              HuiSeverity.error,
              path,
              "Invalid color literal \"{value}\".",
              messageArguments: <String, Object?>{'value': value},
            );
          }
        } on PExprException catch (e) {
          add(
            HuiSeverity.error,
            path,
            "Invalid color literal \"{value}\": {message}",
            messageArguments: <String, Object?>{
              'value': value,
              'message': e.message,
            },
          );
        }
        return;
      }
      add(
        HuiSeverity.error,
        path,
        'Must be a number, boolean, or string constant.',
      );
    });
  }

  void checkSpecial(String? special, String path) {
    if (special == null) return;
    if (!_previewSpecialValueSet.contains(special)) {
      add(
        HuiSeverity.error,
        path,
        "Unknown special value \"{special}\"; must be one of {join}.",
        messageArguments: <String, Object?>{
          'special': special,
          'join': _previewSpecialValueSet.join(", "),
        },
      );
    }
  }

  void checkNames(
    List<String> names,
    String pathPrefix,
    Set<String>? known,
    String kind,
  ) {
    for (int i = 0; i < names.length; i++) {
      final String raw = names[i];
      final String upper = raw.toUpperCase();
      final String path = '$pathPrefix[$i]';
      if (upper.contains('*')) {
        if (known != null && known.isNotEmpty) {
          final bool anyMatch = known.any(
            (String candidate) =>
                previewMatchesGlob(upper, candidate.toUpperCase()),
          );
          if (!anyMatch) {
            add(
              HuiSeverity.info,
              path,
              "Glob \"{raw}\" does not currently match any known {kind}.",
              fix:
                  'Double check the pattern; a target added later can still '
                  'match it.',
              messageArguments: <String, Object?>{'raw': raw, 'kind': kind},
            );
          }
        }
        continue;
      }
      // Catalog keys are the server's own registry casing (lowercase, e.g.
      // "furnace" from `HuiCatalogs.materialKeys`), while every match name in
      // this format is written in Bukkit enum casing (e.g. "FURNACE") -
      // compare case-insensitively so a perfectly valid exact name never
      // warns as unknown.
      if (known != null &&
          known.isNotEmpty &&
          !known.any((String candidate) => candidate.toUpperCase() == upper)) {
        add(
          HuiSeverity.warning,
          path,
          "Unknown {kind} \"{raw}\"; it may still be valid on a newer server.",
          messageArguments: <String, Object?>{'kind': kind, 'raw': raw},
        );
      }
    }
  }

  if (doc.textStyle != null) {
    issues.addAll(validateIconDisplayStyle(doc.textStyle!, path: 'textStyle'));
  }
  if (doc.itemStyle != null) {
    issues.addAll(validateIconDisplayStyle(doc.itemStyle!, path: 'itemStyle'));
  }

  // --- match / variants ------------------------------------------------
  checkSpecial(doc.match.special, 'match.special');
  checkNames(
    doc.match.blocks,
    'match.blocks',
    knownMaterials,
    'block material',
  );
  checkNames(
    doc.match.entities,
    'match.entities',
    knownEntityTypes,
    'entity type',
  );
  checkVarsMap(doc.match.vars, 'match.vars');

  bool anyVariantMatches = false;
  for (int i = 0; i < doc.variants.length; i++) {
    final HuiPreviewVariant variant = doc.variants[i];
    checkSpecial(variant.special, 'variants[$i].special');
    checkNames(
      variant.blocks,
      'variants[$i].blocks',
      knownMaterials,
      'block material',
    );
    checkNames(
      variant.entities,
      'variants[$i].entities',
      knownEntityTypes,
      'entity type',
    );
    checkVarsMap(variant.vars, 'variants[$i].vars');
    if (variant.blocks.isNotEmpty ||
        variant.entities.isNotEmpty ||
        variant.special != null) {
      anyVariantMatches = true;
    }
  }

  final bool matchEmpty =
      doc.match.blocks.isEmpty &&
      doc.match.entities.isEmpty &&
      doc.match.special == null;
  if (matchEmpty && !anyVariantMatches) {
    add(
      HuiSeverity.info,
      'match',
      'This document declares no blocks, entities or special marker, and '
          'neither does any variant, so it will never be selected for '
          'anything in game.',
      fix: 'Add at least one block or entity to match, or a special value.',
    );
  }

  // --- card --------------------------------------------------------------
  checkExpr(
    previewShowExpression(doc.show),
    'show',
    const <String>{},
    requireBoolean: true,
  );
  final HuiPreviewCard? card = doc.card;
  if (card != null) {
    checkExpr(
      previewShowExpression(card.show),
      'card.show',
      const <String>{},
      requireBoolean: true,
    );
    for (final MapEntry<String, int?> entry in <String, int?>{
      'padding': card.padding,
      'borderWidth': card.borderWidth,
      'trayPadding': card.trayPadding,
      'titleHeight': card.titleHeight,
      'titleGap': card.titleGap,
    }.entries) {
      if (entry.value != null && (entry.value! < 0 || entry.value! > 256)) {
        add(
          HuiSeverity.error,
          'card.${entry.key}',
          'Font pixels must be between 0 and 256.',
        );
      }
    }
    for (final MapEntry<String, String?> entry in <String, String?>{
      'backgroundArgb': card.backgroundArgb,
      'trayArgb': card.trayArgb,
      'borderArgb': card.borderArgb,
      'titleArgb': card.titleArgb,
    }.entries) {
      if (entry.value != null &&
          !RegExp(r'^#[a-fA-F0-9]{8}$').hasMatch(entry.value!)) {
        add(
          HuiSeverity.error,
          'card.${entry.key}',
          'ARGB color must use exactly eight hexadecimal digits',
        );
      }
    }
    checkExpr(card.framed, 'card.framed', const <String>{});
    checkExpr(card.title, 'card.title', const <String>{});
    checkExpr(card.accent, 'card.accent', const <String>{});
  }

  // --- elements ------------------------------------------------------------
  int totalTemplateCount = 0;
  for (int i = 0; i < doc.elements.length; i++) {
    final HuiPreviewElement element = doc.elements[i];
    final String path = 'elements[$i]';
    final String type = element.type;
    if (element.style != null) {
      issues.addAll(
        validateIconDisplayStyle(element.style!, path: '$path.style'),
      );
    }
    if (element.box != null) {
      issues.addAll(validateHologramBox(element.box!, path: '$path.box'));
    }

    if (!_previewElementTypeSet.contains(type)) {
      add(
        HuiSeverity.error,
        '$path.type',
        type.isEmpty
            ? 'Element type is required: one of panel, cell, slot, label.'
            : 'Unknown element type "$type"; must be one of panel, cell, '
                  'slot, label.',
      );
      totalTemplateCount += 1;
      // The plugin never even reads the rest of an element whose type it
      // does not recognise; piling on more issues for fields that would
      // never run would be noise, not help.
      continue;
    }

    Set<String> scope = const <String>{};
    final HuiPreviewRepeat? repeat = element.repeat;
    if (repeat != null) {
      final String varName = (repeat.varName == null || repeat.varName!.isEmpty)
          ? 'i'
          : repeat.varName!;
      if (!_previewIdentifierPattern.hasMatch(varName)) {
        add(
          HuiSeverity.error,
          '$path.repeat.var',
          "Repeat var \"{varName}\" must be a valid identifier.",
          messageArguments: <String, Object?>{'varName': varName},
        );
      } else if (varName == 'vars' || previewFlatCatalog.contains(varName)) {
        add(
          HuiSeverity.error,
          '$path.repeat.var',
          "Repeat var \"{varName}\" collides with a reserved variable name and would be unreachable.",
          messageArguments: <String, Object?>{'varName': varName},
        );
      } else {
        scope = <String>{varName};
      }

      double? countConstant;
      if (repeat.count == null) {
        add(
          HuiSeverity.error,
          '$path.repeat.count',
          'repeat.count is required.',
        );
      } else {
        // The count itself is evaluated in an EMPTY scope: the repeat var is
        // not in scope for its own count expression.
        checkExpr(repeat.count, '$path.repeat.count', const <String>{});
        countConstant = previewFoldConstantNumber(repeat.count);
        if (countConstant != null && countConstant > previewMaxRepeatCount) {
          add(
            HuiSeverity.error,
            '$path.repeat.count',
            "Constant repeat count {previewFormatNumber} exceeds {previewMaxRepeatCount}.",
            messageArguments: <String, Object?>{
              'previewFormatNumber': _previewFormatNumber(countConstant),
              'previewMaxRepeatCount': previewMaxRepeatCount,
            },
          );
        }
      }
      totalTemplateCount += countConstant == null
          ? 1
          : (countConstant.floor() < 0 ? 0 : countConstant.floor());
    } else {
      totalTemplateCount += 1;
    }

    checkExpr(element.x, '$path.x', scope);
    checkExpr(element.y, '$path.y', scope);
    checkExpr(element.z, '$path.z', scope);
    checkExpr(element.visible, '$path.visible', scope);
    checkExpr(
      previewShowExpression(element.show),
      '$path.show',
      scope,
      requireBoolean: true,
    );

    switch (type) {
      case 'panel':
        if (element.width == null) {
          add(
            HuiSeverity.error,
            '$path.width',
            'width is required for type panel.',
          );
        } else {
          checkExpr(element.width, '$path.width', scope);
        }
        if (element.height == null) {
          add(
            HuiSeverity.error,
            '$path.height',
            'height is required for type panel.',
          );
        } else {
          checkExpr(element.height, '$path.height', scope);
        }
        if (element.color == null) {
          add(
            HuiSeverity.error,
            '$path.color',
            'color is required for type panel.',
          );
        } else {
          checkExpr(element.color, '$path.color', scope);
        }
      case 'cell':
        if (element.size == null) {
          add(
            HuiSeverity.error,
            '$path.size',
            'size is required for type cell.',
          );
        } else {
          checkExpr(element.size, '$path.size', scope);
        }
        if (element.color == null) {
          add(
            HuiSeverity.error,
            '$path.color',
            'color is required for type cell.',
          );
        } else {
          checkExpr(element.color, '$path.color', scope);
        }
      case 'slot':
        if (element.size == null) {
          add(
            HuiSeverity.error,
            '$path.size',
            'size is required for type slot.',
          );
        } else {
          checkExpr(element.size, '$path.size', scope);
        }
        if (element.index == null) {
          add(
            HuiSeverity.error,
            '$path.index',
            'index is required for type slot.',
          );
        } else {
          checkExpr(element.index, '$path.index', scope);
        }
        if (element.wellColor != null) {
          checkExpr(element.wellColor, '$path.wellColor', scope);
        }
      case 'label':
        if (element.text == null) {
          add(
            HuiSeverity.error,
            '$path.text',
            'text is required for type label.',
          );
        } else {
          checkExpr(element.text, '$path.text', scope);
        }
        if (element.background != null) {
          checkExpr(element.background, '$path.background', scope);
        }
    }
  }

  if (totalTemplateCount > previewMaxTotalTemplates) {
    add(
      HuiSeverity.error,
      'elements',
      "Total compiled element count ({totalTemplateCount}, after expanding repeats) exceeds {previewMaxTotalTemplates}.",
      messageArguments: <String, Object?>{
        'totalTemplateCount': totalTemplateCount,
        'previewMaxTotalTemplates': previewMaxTotalTemplates,
      },
    );
  }

  return issues;
}

String _previewFormatNumber(double value) {
  if (value.isFinite && value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value.toString();
}

/// The particle layers whose number names nothing that the card draws.
Iterable<HuiIssue> _lostTargets(HuiPreviewDoc doc) sync* {
  List<CardTargetSpot>? spots;
  for (final (int index, GlossParticleLayer layer)
      in doc.particleLayers.indexed) {
    final String? component = layer.target.component;
    if (layer.target.scope != 'component' || component == null) continue;
    spots ??= cardTargetSpots(
      buildCardScene(
        doc,
        (PreviewSimController()..sync(doc, 0, PreviewLangCatalog.empty)).sim,
      ),
    );
    if (cardTargetOf(spots, component) != null) continue;
    yield HuiIssue(
      severity: HuiSeverity.warning,
      path: 'particleLayers[$index].target.component',
      message: 'The card draws nothing with the number {name}.',
      messageArguments: <String, Object?>{'name': component},
      fix: 'Choose an element.',
    );
  }
}
