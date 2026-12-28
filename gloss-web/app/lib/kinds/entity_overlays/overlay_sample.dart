import 'dart:math' as math;

import '../../logic/entity_overlay_preview.dart';
import '../../model/gloss_entity_overlays.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../stage/sample.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'entity_overlays_spec.dart';
import 'target.dart';

/// The creature of the sample, as an overlay knows it, with the [health] that
/// is left. The last hit took [damage], [sinceHitMs] ago.
EntityOverlaySample overlaySample(
  Sample sample, {
  double? health,
  double damage = 0,
  int sinceHitMs = 0,
}) {
  T own<T>(SampleRow row) =>
      sample.extra<T>(WorkspaceDocKind.entityOverlays, row);
  final String type = own<String>(targetRow);
  final double most = own<double>(EntityOverlaysSpec.maxHealth);
  return EntityOverlaySample(
    // A player is called what he is called, whatever is written on a tag.
    name: type == 'player' ? sample.name : own<String>(EntityOverlaysSpec.name),
    entityType: type.toUpperCase(),
    world: sample.world,
    health: health ?? math.min(own<double>(EntityOverlaysSpec.health), most),
    maxHealth: most,
    attack: own<double>(EntityOverlaysSpec.attack),
    armor: own<double>(EntityOverlaysSpec.armor),
    distance: sample.distance,
    damage: damage,
    sinceHitMs: sinceHitMs,
    player: type == 'player',
    react: own<bool>(EntityOverlaysSpec.react),
    stackCount: own<double>(EntityOverlaysSpec.stack).round(),
    adapt: own<bool>(EntityOverlaysSpec.adapt),
    insight: own<bool>(EntityOverlaysSpec.insight),
    adaptExclusive: own<bool>(EntityOverlaysSpec.exclusive),
  );
}

/// The words in braces of a line, for the creature of the sample.
Map<String, String> overlayTokens(PropertyContext part) {
  final EntityOverlaySample sample = overlaySample(part.session.sample);
  final GlossEntityOverlaysDoc? document =
      part.workspace.store.entityOverlaysDoc;
  return <String, String>{
    '{name}': sample.name,
    if (document != null)
      for (final MapEntry<String, String> token in entityOverlayTokens(
        document,
        sample,
      ).entries)
        '{${token.key}}': token.value,
  };
}
