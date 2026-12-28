library;

import 'gloss_show.dart';

import '../l10n/hui_localizations.dart';
import '../model/gloss_entity_overlays.dart';
import '../model/gloss_names.dart';
import '../model/gloss_presentation_variant.dart';
import 'presentation_variants.dart';
import '../model/preview_doc.dart';
import 'gloss_particle_text.dart';
import 'gloss_text.dart';
import 'mc_text.dart';
import 'preview_expr.dart';

const List<String> entityOverlayVariables = <String>[
  'entity.health',
  'entity.maxHealth',
  'entity.healthPercent',
  'entity.name',
  'entity.named',
  'entity.type',
  'entity.typeName',
  'entity.damage',
  'entity.damaged',
  'entity.attack',
  'entity.armor',
  'entity.stackCount',
  'entity.distance',
  'insight.active',
];

const double glossEntityOverlayNameTagClearance = 0.25;

double entityOverlayPaneOffset(
  GlossEntityOverlaysDoc doc,
  EntityOverlaySample sample,
) {
  final bool keepsVanillaName =
      sample.player || (!doc.overrideNametag && sample.name.trim().isNotEmpty);
  return doc.verticalOffset.clamp(-2, 8).toDouble() +
      (keepsVanillaName ? glossEntityOverlayNameTagClearance : 0);
}

final class EntityOverlaySample {
  const EntityOverlaySample({
    this.name = 'Sample sentinel',
    this.entityType = 'ZOMBIE',
    this.world = 'world',
    this.health = 14,
    this.maxHealth = 20,
    this.attack = 3,
    this.armor = 2,
    this.distance = 6,
    this.damage = 0,
    this.sinceHitMs = 0,
    this.player = false,
    this.react = false,
    this.stackCount = 4,
    this.adapt = false,
    this.insight = false,
    this.adaptExclusive = false,
    this.insightDetails,
  });

  final String name;
  final String entityType;
  final String world;
  final double health;
  final double maxHealth;
  final double attack;
  final double armor;
  final double distance;
  final double damage;
  final int sinceHitMs;
  final bool player;
  final bool react;
  final int stackCount;
  final bool adapt;
  final bool insight;
  final bool adaptExclusive;
  final List<String>? insightDetails;
}

/// What stands for the words in braces of a line, by their names. `name` and
/// `insight` are texts of the server, so whoever draws them puts them in.
Map<String, String> entityOverlayTokens(
  GlossEntityOverlaysDoc doc,
  EntityOverlaySample sample,
) {
  final Map<String, Object> values = entityOverlayExpressionSamples(
    doc,
    sample,
  ).values;
  final bool hit = values['entity.damaged']! as bool;
  return <String, String>{
    'bar': _bar(doc, sample, hit),
    'health': doc.healthBar.number(sample.health.clamp(0, sample.maxHealth)),
    'max_health': doc.healthBar.number(sample.maxHealth),
    'count': doc.healthBar.number(values['entity.stackCount']! as double),
    'attack': doc.healthBar.number(sample.attack),
    'armor': doc.healthBar.number(sample.armor),
    'damage': doc.healthBar.number(hit ? sample.damage : 0),
    'type': sample.entityType.toLowerCase(),
    'distance': doc.healthBar.number(sample.distance),
  };
}

final class EntityOverlayPreview {
  const EntityOverlayPreview({
    required this.rows,
    this.from = const <int>[],
    this.hiddenReason,
    this.errors = const <String>[],
  });

  final List<GlossLineRender> rows;

  /// The line of the document that each row comes from. Empty when a value
  /// with a line break took more rows than one.
  final List<int> from;
  final String? hiddenReason;
  final List<String> errors;
  List<String> get lines => <String>[
    for (final GlossLineRender row in rows) row.plainText,
  ];
  bool get visible => hiddenReason == null;
}

GlossTextExpressionSamples entityOverlayExpressionSamples(
  GlossEntityOverlaysDoc doc,
  EntityOverlaySample sample, {
  GlossNamesCatalog names = const GlossNamesCatalog(),
}) {
  final bool hit =
      sample.damage > 0 &&
      sample.sinceHitMs < doc.hitHighlightMs.clamp(0, 10000);
  return GlossTextExpressionSamples(
    names: names,
    values: <String, Object>{
      'entity.health': sample.health.clamp(0, sample.maxHealth),
      'entity.maxHealth': sample.maxHealth,
      'entity.healthPercent': (sample.health / sample.maxHealth * 100).clamp(
        0,
        100,
      ),
      'entity.name': sample.name,
      'entity.named': sample.name.trim().isNotEmpty,
      'entity.type': sample.entityType.toLowerCase(),
      'entity.damage': hit ? sample.damage : 0.0,
      'entity.damaged': hit,
      'entity.attack': sample.attack,
      'entity.armor': sample.armor,
      'entity.stackCount': sample.react
          ? sample.stackCount.clamp(1, 2147483647).toDouble()
          : 1.0,
      'entity.distance': sample.distance,
      'world.name': sample.world,
      'world.time': 6000.0,
      'insight.active':
          sample.adapt &&
          sample.insight &&
          (sample.insightDetails == null || sample.insightDetails!.isNotEmpty),
    },
  );
}

EntityOverlayPreview resolveEntityOverlayPreview(
  GlossEntityOverlaysDoc doc,
  EntityOverlaySample sample, {
  GlossAnimationResolver animations = const GlossNoAnimations(),
  GlossEmojiResolver emoji = const GlossNoEmoji(),
  int nowMs = 0,
  GlossNamesCatalog names = const GlossNamesCatalog(),
}) {
  final String? hidden = _hiddenReason(doc, sample);
  if (hidden != null) {
    return EntityOverlayPreview(
      rows: const <GlossLineRender>[],
      hiddenReason: hidden,
    );
  }
  final GlossTextExpressionSamples samples = entityOverlayExpressionSamples(
    doc,
    sample,
    names: names,
  );
  final GlossTextExpressionScope scope = GlossTextExpressionScope(
    nowMs,
    samples,
  );
  final GlossPresentationVariant? variant = resolvePresentationVariant(
    doc.variants,
    scope: scope,
    nowMs: nowMs,
  );
  if (variant != null) {
    doc = GlossEntityOverlaysDoc.fromJson(<String, Object?>{
      ...doc.toJson(),
      ...variant.presentation,
      'variants': <Object?>[],
    });
  }
  final List<String> errors = <String>[];
  if (!_shown(doc.show, scope, errors)) {
    return EntityOverlayPreview(
      rows: const <GlossLineRender>[],
      hiddenReason: huiText('The pane visibility expression is false.'),
      errors: errors,
    );
  }
  final Map<String, String> tokens = entityOverlayTokens(doc, sample);
  final List<String> details = sample.adapt && sample.insight
      ? sample.insightDetails ??
            <String>[
              '&b${names.name(GlossNameCategory.entities, sample.player ? 'player' : sample.entityType)}',
              '&7Speed &f0.23 &8| &7Jump &f0.42',
              '&7Toughness &f0 &8| &7Knockback resistance &f0 &8| &7Detection range &f35',
            ]
      : const <String>[];
  // `EntityOverlayText.prepare` joins every shown row into one display, so a
  // colour or format runs on into the next row like the client draws it.
  final List<String> templates = <String>[];
  final List<int> from = <int>[];
  final Map<String, String> literals = <String, String>{};
  final Map<String, String> markers = <String, String>{};
  for (final (int at, GlossEntityOverlayLine line) in doc.lines.indexed) {
    if (!_shown(line.show, scope, errors)) continue;
    if (line.type == 'spacer') {
      templates.add(' ');
      from.add(at);
      continue;
    }
    final List<String> values = line.type == 'insight'
        ? details
        : const <String>[''];
    for (final String detail in values) {
      from.add(at);
      templates.add(
        _format(line.text, <String, String>{
          ...tokens,
          'name': _protectLiteral(sample.name, literals, markers),
          'insight': _protectLiteral(detail, literals, markers),
        }),
      );
    }
  }
  final List<GlossLineRender> rows = <GlossLineRender>[];
  if (templates.isNotEmpty) {
    final GlossLineRender pipeline = renderGlossLine(
      templates.join('\n'),
      animations: animations,
      emoji: emoji,
      nowMs: nowMs,
      expressionSamples: samples,
      expressionLiteralEncoder: (String value) =>
          _protectLiteral(value, literals, markers),
    );
    errors.addAll(pipeline.expressionErrors);
    if (pipeline.particleSpanError != null) {
      errors.add(pipeline.particleSpanError!);
    }
    rows.addAll(glossDisplayLines(_richLine(pipeline, literals)));
  }
  if (rows.isEmpty ||
      rows.every((GlossLineRender row) => row.plainText.trim().isEmpty)) {
    return EntityOverlayPreview(
      rows: rows,
      hiddenReason: huiText('No lines are visible for this sample.'),
      errors: errors,
    );
  }
  return EntityOverlayPreview(
    rows: rows,
    from: from.length == rows.length ? from : const <int>[],
    errors: errors,
  );
}

bool _shown(Object? raw, PExprScope scope, List<String> errors) {
  if (raw == null) return true;
  if (raw is bool) return raw;
  if (raw is! String) {
    errors.add('Expected a boolean or expression string');
    return false;
  }
  try {
    return evalBool(
      parsePreviewExpr(previewShowExpression(raw)! as String),
      GlossShowScope(scope: scope),
    );
  } on PExprException catch (error) {
    errors.add(error.message);
    return false;
  }
}

String _protectLiteral(
  String raw,
  Map<String, String> literals,
  Map<String, String> markers,
) {
  final StringBuffer output = StringBuffer();
  String formatting = '';
  int index = 0;
  final RegExp code = RegExp(
    r'(?:[&§]x(?:[&§][0-9a-fA-F]){6}|[&§][0-9a-fA-Fk-oK-OrR]|\[[0-9a-fA-F]{6}\])',
  );
  while (index < raw.length) {
    final Match? color = code.matchAsPrefix(raw, index);
    if (color != null) {
      final String source = color.group(0)!;
      if (source.startsWith('[') ||
          '0123456789abcdefrx'.contains(source[1].toLowerCase())) {
        formatting = source;
      } else {
        formatting += source;
      }
      index = color.end;
      continue;
    }
    final bool pair =
        raw.codeUnitAt(index) >= 0xD800 &&
        raw.codeUnitAt(index) <= 0xDBFF &&
        index + 1 < raw.length;
    final int length = pair ? 2 : 1;
    final String character = raw.substring(index, index + length);
    final String value = '$formatting$character';
    final String marker = markers.putIfAbsent(value, () {
      final String next = String.fromCharCode(0xE000 + markers.length);
      literals[next] = value;
      return next;
    });
    output.write(marker);
    index += length;
  }
  return output.toString();
}

GlossLineRender _richLine(
  GlossLineRender pipeline,
  Map<String, String> literals,
) {
  final McTextResult parsed = parseMcDisplayText(pipeline.renderedText);
  final List<GlossTextPiece> pieces = <GlossTextPiece>[];
  for (int row = 0; row < parsed.lines.length; row++) {
    if (row > 0) pieces.add(const GlossTextRun(McSpan(text: '\n')));
    for (final McSpan span in parsed.lines[row]) {
      int offset = 0;
      final RegExp markers = RegExp('[\uE000-\uEFFF]');
      for (final Match match in markers.allMatches(span.text)) {
        if (match.start > offset) {
          pieces.add(
            GlossTextRun(
              span.withText(span.text.substring(offset, match.start)),
            ),
          );
        }
        pieces.addAll(<GlossTextPiece>[
          for (final McSpan literal in renderGlossLiteralSpans(
            literals[match.group(0)] ?? '',
            initial: span,
          ))
            GlossTextRun(literal),
        ]);
        offset = match.end;
      }
      if (offset < span.text.length) {
        pieces.add(GlossTextRun(span.withText(span.text.substring(offset))));
      }
    }
  }
  String plainPrefix(int end) {
    String source = pipeline.renderedText.substring(
      0,
      end.clamp(0, pipeline.renderedText.length),
    );
    final String plain = parseMcDisplayText(source).plainText;
    return literals.entries.fold(
      plain,
      (String value, MapEntry<String, String> literal) => value.replaceAll(
        literal.key,
        renderGlossLiteralSpans(literal.value)
            .map((McSpan span) => span.text)
            .join(),
      ),
    );
  }

  final String plain = pieces
      .whereType<GlossTextRun>()
      .map((GlossTextRun run) => run.span.text)
      .join();
  return GlossLineRender(
    pieces: pieces,
    usedAnimations: pipeline.usedAnimations,
    missingAnimations: pipeline.missingAnimations,
    placeholders: pipeline.placeholders,
    metrics: pipeline.metrics,
    expressions: pipeline.expressions,
    expressionErrors: <String>[
      ...pipeline.expressionErrors,
      ...parsed.warnings,
    ],
    renderedText: plain,
    particleSpans: <GlossParticleTextSpan>[
      for (final GlossParticleTextSpan span in pipeline.particleSpans)
        GlossParticleTextSpan(
          name: span.name,
          start: plainPrefix(span.start).length,
          end: plainPrefix(span.end).length,
        ),
    ],
    particleSpanError: pipeline.particleSpanError,
  );
}

String? _hiddenReason(GlossEntityOverlaysDoc doc, EntityOverlaySample sample) {
  if (!doc.enabled) return huiText('Entity overlays are disabled.');
  if (!sample.maxHealth.isFinite ||
      sample.maxHealth <= 0 ||
      !sample.health.isFinite ||
      sample.health <= 0) {
    return huiText('The sample entity is no longer alive.');
  }
  if (sample.distance > doc.range.clamp(1, 64) &&
      !(sample.adapt && sample.insight)) {
    return huiText('The sample entity is outside the display range.');
  }
  if (sample.player && !doc.includePlayers) {
    return huiText('Player overlays are disabled.');
  }
  if (doc.blacklistWorlds.contains(sample.world)) {
    return huiText('The sample world is excluded.');
  }
  if (doc.excludedEntityTypes.any(
    (String type) => type.toUpperCase() == sample.entityType.toUpperCase(),
  )) {
    return huiText('The sample entity type is excluded.');
  }
  if (sample.adapt && sample.adaptExclusive && !sample.insight) {
    return huiText('Adapt exclusive mode requires an active Insight target.');
  }
  return null;
}

String _bar(GlossEntityOverlaysDoc doc, EntityOverlaySample sample, bool hit) =>
    doc.healthBar.render(
      doc.healthSegments,
      sample.health,
      sample.maxHealth,
      sample.health + (hit ? sample.damage : 0),
    );

String _format(String source, Map<String, String> tokens) =>
    source.replaceAllMapped(
      RegExp(r'(?<!\{)\{([a-z_]+)\}(?!\})'),
      (Match match) => tokens[match.group(1)] ?? match.group(0)!,
    );
