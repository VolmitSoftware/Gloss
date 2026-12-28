/// What the particles of a menu text or of a label are measured with.
library;

import 'package:gloss_editor/logic/canvas/particle_letters.dart';
import 'package:gloss_editor/logic/gloss_particle_text.dart';
import 'package:test/test.dart';

String _letters(String text) => text.replaceAll(RegExp('§.'), '');

void main() {
  test('tags have no width', () {
    final GlossParticleTextRendered text = particleLetters(
      '<gradient:#FFAA00:#FF55FF>Welcome</gradient>\n&7to <bold>us</bold>',
      const <GlossParticleTextSpan>[],
    );
    expect(_letters(text.text), 'Welcome\nto us');
    expect(text.text, endsWith('§lus'));
  });

  test('a named part keeps its letters behind tags', () {
    const String source = '<red>Pie</red> of the <red>day</red>';
    final int start = source.indexOf('the');
    final GlossParticleTextRendered text = particleLetters(
      source,
      <GlossParticleTextSpan>[
        GlossParticleTextSpan(name: 'day', start: start, end: source.length),
      ],
    );
    final GlossParticleTextSpan day = text.spans.single;
    expect(_letters(text.text.substring(day.start, day.end)), 'the day');
  });
}
