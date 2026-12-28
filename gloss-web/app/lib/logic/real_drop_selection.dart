library;

import '../config/showcase_flavor.dart' show ShowcaseDrop;
import '../model/gloss_real_drops.dart';
import 'drops/drop_event.dart';
import 'scoreboard_selection.dart';

String? glossResolveRealDropVariantId(
  GlossRealDropSettingsDoc doc,
  GlossConditionContext context,
) {
  final List<GlossRealDropVariant> matches = <GlossRealDropVariant>[
    for (final GlossRealDropVariant variant in doc.variants)
      if (glossConditionMatches(variant.when, context).matches) variant,
  ]..sort(_compareVariants);
  return matches.isEmpty ? null : matches.first.id;
}

int _compareVariants(GlossRealDropVariant first, GlossRealDropVariant second) {
  final int priority = second.priority.compareTo(first.priority);
  return priority != 0 ? priority : first.id.compareTo(second.id);
}

/// The look that a stack gets, or null for one that Gloss leaves as the game
/// draws it.
GlossRealDropPresentation? dropLook(
  GlossRealDropSettingsDoc doc,
  ShowcaseDrop stack, {
  required String world,
  bool isInWater = false,
}) {
  final String? id = glossResolveRealDropVariantId(
    doc,
    GlossConditionContext(
      variables: dropEvent(stack, world: world, isInWater: isInWater),
    ),
  );
  final GlossRealDropPresentation look = id == null
      ? doc.presentation
      : doc.variants
            .firstWhere((GlossRealDropVariant it) => it.id == id)
            .presentation;
  bool names(List<String> list, String name) => list.any(
    (String one) => one.trim().toLowerCase() == name.trim().toLowerCase(),
  );
  return names(look.filters.disabledWorlds, world) ||
          names(look.filters.materialBlacklist, stack.material)
      ? null
      : look;
}
