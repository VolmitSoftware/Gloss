import 'dart:math' as math;

import '../gloss_particle_text.dart';
import '../gloss_text.dart' show glossMarkupSpans;
import '../mc_text.dart' show McSpan;

/// What the plugin measures for the particles of the text [source]: its
/// letters behind a code for their width. Tags have become codes by then
/// (`ParticleText.renderLegacy`), and [spans] go along.
GlossParticleTextRendered particleLetters(
  String source,
  List<GlossParticleTextSpan> spans,
) {
  final StringBuffer text = StringBuffer();
  // Where each letter starts, and where the last one ends.
  final List<int> starts = <int>[];
  for (final McSpan span in glossMarkupSpans(source)) {
    text.write(span.bold ? '§l' : '§r');
    for (int at = 0; at < span.text.length; at++) {
      starts.add(text.length + at);
    }
    text.write(span.text);
  }
  starts.add(text.length);
  int placeOf(int inSource) {
    final int letters = glossMarkupSpans(source.substring(0, inSource))
        .fold(0, (int sum, McSpan span) => sum + span.text.length);
    return starts[math.min(letters, starts.length - 1)];
  }

  return GlossParticleTextRendered(
    text: '$text',
    spans: <GlossParticleTextSpan>[
      for (final GlossParticleTextSpan span in spans)
        GlossParticleTextSpan(
          name: span.name,
          start: placeOf(span.start),
          end: placeOf(span.end),
        ),
    ],
  );
}
