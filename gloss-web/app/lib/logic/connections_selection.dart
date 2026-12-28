/// Which connection message a given reader actually sees.
///
/// The runtime sorts the variants by priority when it loads the file
/// (`Section.copyVariants`); equal ones stay in the order of the file.
library;

import 'scoreboard_selection.dart';
import '../model/gloss_connections.dart';
import 'gloss_show.dart';

/// What somebody's coming or going says to one reader.
typedef GlossConnectionLine = ({
  /// The section that counts. The first time somebody comes, `join` stands in
  /// for a `firstJoin` that is off.
  String section,

  /// Whether Gloss speaks. The game writes its own line while it does not.
  bool announced,

  /// The place of the variant in the file, or -1.
  int look,

  /// Empty for nothing at all.
  String text,
});

/// `ConnectionLines` for one of [glossConnectionsSectionKeys]: [subject] decides
/// whether Gloss speaks, and [reader] which text it is.
GlossConnectionLine glossConnectionLine(
  GlossConnectionsDoc doc,
  String event, {
  required GlossConditionContext subject,
  required GlossConditionContext reader,
}) {
  final String key = event == 'firstJoin' && !doc.section(event).enabled
      ? 'join'
      : event;
  final GlossConnectionsSection section = doc.section(key);
  if (!section.present ||
      !section.enabled ||
      !glossShowMatches(doc.extras['show'], scope: subject) ||
      !glossShowMatches(section.extras['show'], scope: subject)) {
    return (section: key, announced: false, look: -1, text: '');
  }
  int look = -1;
  for (final (int at, GlossConnectionsVariant variant)
      in section.variants.indexed) {
    if (look >= 0 && variant.priority <= section.variants[look].priority) {
      continue;
    }
    if (variant.when.trim().isNotEmpty &&
        glossConditionMatches(variant.when, reader).matches) {
      look = at;
    }
  }
  return (
    section: key,
    announced: true,
    look: look,
    text: look < 0
        ? section.presentation.text
        : section.variants[look].presentation.text,
  );
}
