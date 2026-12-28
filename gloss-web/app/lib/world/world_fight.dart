import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' show Vector3;

import '../kinds/damage_indicators/damage_things.dart';
import '../logic/damage_gates.dart';
import '../logic/damage_indicator_preview.dart';
import '../logic/scoreboard_selection.dart';
import '../logic/world_choice.dart' show damagePresentation;
import '../model/gloss_damage_indicators.dart';
import '../model/gloss_names.dart';

/// Who was hit, and what a look needs to know about it.
typedef WorldHit = ({
  String type,
  String name,
  String by,
  Vector3 feet,
  bool isCritical,
});

/// The numbers over creatures that were hit.
final class WorldFight {
  final Map<String, WorldHit> _hits = <String, WorldHit>{};
  final List<({int number, DamageNumber shown, int until})> _numbers =
      <({int number, DamageNumber shown, int until})>[];
  GlossDamageIndicatorsDoc? _doc;
  late DamageGates _gates;
  int _count = 0;

  /// Those that are on their way, with the number that each one keeps.
  Iterable<(int, DamageNumber)> get numbers => _numbers.map(
    (({int number, DamageNumber shown, int until}) it) => (it.number, it.shown),
  );

  void clear() {
    _hits.clear();
    _numbers.clear();
    _doc = null;
  }

  /// [amount] health goes away from the creature [key].
  void hit(String key, WorldHit hit, double amount, int tick) {
    if (_doc == null) return;
    _hits[key] = hit;
    _gates.hit(key, -amount, tick);
  }

  /// Lets the numbers of [doc] come and go. Call it before the hits of [tick].
  void step(
    GlossDamageIndicatorsDoc? doc,
    int tick, {
    required int seed,
    GlossNamesCatalog? names,
  }) {
    if (!identical(doc, _doc)) {
      _doc = doc;
      _numbers.clear();
      if (doc != null) _gates = DamageGates(doc.limits);
    }
    _numbers.removeWhere(
      (({int number, DamageNumber shown, int until}) it) => tick >= it.until,
    );
    if (doc == null) return;
    for (final DamageShown shown in _gates.advance(tick)) {
      final WorldHit? hit = _hits[shown.entity];
      final GlossDamageIndicatorPresentation? look = hit == null
          ? null
          : _lookOf(doc, shown, hit);
      if (look == null) continue;
      final int number = _count++;
      _numbers.add((
        number: number,
        shown: DamageNumber(
          tick: tick.toDouble(),
          amount: shown.amount,
          look: look,
          feet: hit!.feet,
          seed: seed + number,
          names: <String, String>{
            '{cause}': (names ?? const GlossNamesCatalog()).name(
              GlossNameCategory.damageCauses,
              'entity_attack',
            ),
            '{source}': hit.by,
            '{target}': hit.name,
          },
        ),
        until: tick + math.max(1, (doc.limits.lifetimeMs / 50).ceil()),
      ));
    }
  }

  static GlossDamageIndicatorPresentation? _lookOf(
    GlossDamageIndicatorsDoc doc,
    DamageShown shown,
    WorldHit hit,
  ) {
    final GlossConditionContext event =
        buildDamageIndicatorPreviewConditionContext(
          kind: shown.damage
              ? DamageIndicatorPreviewKind.damage
              : DamageIndicatorPreviewKind.healing,
          amount: shown.amount,
          critical: hit.isCritical,
        );
    final GlossConditionContext scope = GlossConditionContext(
      variables: <String, Object?>{
        ...event.variables,
        'subject.type': hit.type,
        'subject.name': hit.name,
        'source.name': hit.by,
      },
      permissions: event.permissions,
      groups: event.groups,
      metrics: event.metrics,
    );
    return damagePresentation(shown.damage ? doc.damage : doc.healing, scope);
  }
}
