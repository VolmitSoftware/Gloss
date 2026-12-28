/// Which surface presentation a given viewer actually gets.
///
/// `SurfaceRuntime` gates a document on its `show` condition and on
/// `select.when`, then takes the highest-priority variant whose condition
/// holds for that viewer and falls back to the document's own presentation.
/// Priority ties break on the variant id, the same deterministic rule the
/// scoreboard uses, so a preview never flickers between two equal candidates.
///
/// What comes back is the AUTHORED presentation; run it through
/// `glossSurfaceEffective` to see what survives `Presentation.forKind`.
library;

import 'scoreboard_selection.dart';
import '../model/gloss_surface.dart';
import 'gloss_show.dart';
import 'preview_expr.dart';

/// Why a surface draws nothing for the sampled viewer.
enum GlossSurfaceSilence {
  eventOnly,

  /// The document `show` condition is false right now.
  documentHidden,

  /// `select.when` is false for this viewer.
  notSelected,

  /// The condition does not compile, and a broken condition fails closed.
  brokenCondition,
}

/// The scope a surface preview evaluates conditions in when the caller has no
/// simulator of its own.
GlossConditionContext glossSurfaceSampleContext() => GlossConditionContext(
  variables: <String, Object?>{...glossScopedSampleValues},
  groups: <String>{'default'},
);

/// Null when the sampled viewer would see this surface, otherwise the reason
/// they would not.
GlossSurfaceSilence? glossSurfaceSilence(
  GlossSurfaceDoc doc, {
  GlossConditionContext? context,
  int nowMs = 0,
}) {
  if (doc.extras['automatic'] == false) return GlossSurfaceSilence.eventOnly;
  final GlossConditionContext scope = context ?? glossSurfaceSampleContext();
  if (!glossShowMatches(doc.extras['show'], scope: scope, nowMs: nowMs)) {
    return GlossSurfaceSilence.documentHidden;
  }
  final ({bool matches, String? error}) selected = glossConditionMatches(
    doc.select.when,
    scope,
  );
  if (selected.error != null) return GlossSurfaceSilence.brokenCondition;
  return selected.matches ? null : GlossSurfaceSilence.notSelected;
}

/// The id of the variant the sampled viewer resolves to, or null when the
/// document's own presentation wins.
String? glossResolveSurfaceVariantId(
  GlossSurfaceDoc doc, {
  GlossConditionContext? context,
}) {
  final List<GlossSurfaceVariant> matches = _matchingVariants(doc, context);
  return matches.isEmpty ? null : matches.first.id;
}

/// The authored presentation the sampled viewer resolves to.
GlossSurfacePresentation glossResolveSurfacePresentation(
  GlossSurfaceDoc doc, {
  GlossConditionContext? context,
}) {
  final List<GlossSurfaceVariant> matches = _matchingVariants(doc, context);
  return matches.isEmpty ? doc.presentation : matches.first.presentation;
}

List<GlossSurfaceVariant> _matchingVariants(
  GlossSurfaceDoc doc,
  GlossConditionContext? context,
) {
  final GlossConditionContext scope = context ?? glossSurfaceSampleContext();
  return <GlossSurfaceVariant>[
    for (final GlossSurfaceVariant variant in doc.variants)
      if (variant.when.trim().isNotEmpty &&
          glossConditionMatches(variant.when, scope).matches)
        variant,
  ]..sort((GlossSurfaceVariant first, GlossSurfaceVariant second) {
    final int priority = second.priority.compareTo(first.priority);
    return priority != 0 ? priority : first.id.compareTo(second.id);
  });
}

/// The part of a boss bar that is full, from 0 to 1: a full bar without an
/// expression, an empty one for an expression that fails or is no number.
double glossSurfaceProgressValue(
  String? progress, {
  GlossConditionContext? context,
}) {
  final String? source = glossSurfaceProgressSource(progress);
  if (source == null || source.isEmpty) return 1;
  try {
    final Object value = evalPreviewExpr(
      parsePreviewExpr(source),
      context ?? glossSurfaceSampleContext(),
    );
    return value is num && value.isFinite ? value.clamp(0, 1).toDouble() : 0;
  } on PExprException {
    return 0;
  }
}

/// How many notches the chosen boss-bar style cuts the bar into; 0 for the
/// solid bar that has none.
int glossSurfaceStyleSegments(String? style) => switch (style) {
  'segmented_6' => 6,
  'segmented_10' => 10,
  'segmented_12' => 12,
  'segmented_20' => 20,
  _ => 0,
};
