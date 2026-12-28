/// What the particles of a text are measured with.
library;

import 'package:block_stage/block_stage.dart' show Eye, ParticleSource, Vector3;
import 'package:gloss_editor/logic/gloss_particle_preview.dart';
import 'package:gloss_editor/logic/gloss_particle_text.dart';
import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/logic/world/config_defaults.dart';
import 'package:gloss_editor/model/particle_layer.dart';
import 'package:gloss_editor/model/vec3.dart';
import 'package:gloss_editor/world/reading_context.dart';
import 'package:gloss_editor/stage/stage_situation.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_particles.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

GlossParticleTextRendered _measured(String text) =>
    particleTextOf(glossDisplayLines(renderGlossLine(text, richText: true)));

String _letters(GlossParticleTextRendered text) =>
    text.text.replaceAll(RegExp('§.'), '');

List<String> _spans(GlossParticleTextRendered text) => <String>[
  for (final GlossParticleTextSpan span in text.spans)
    text.text.substring(span.start, span.end).replaceAll(RegExp('§.'), ''),
];

void main() {
  test('tags have no width, as in the plugin', () {
    final GlossParticleTextRendered text = _measured(
      '<gradient:#FFAA00:#FF55FF>Welcome</gradient> <red>here</red>',
    );
    expect(_letters(text), 'Welcome here');
  });

  test('bold letters are wider', () {
    expect(_measured('a<bold>b</bold>').text, '§ra§lb');
  });

  test('every line of a display counts', () {
    expect(_letters(_measured('&6Market\nTrade')), 'Market\nTrade');
  });

  test('a named part keeps its letters behind tags', () {
    final GlossParticleTextRendered text = _measured(
      '<gradient:#FFAA00:#FF55FF>Pie</gradient> of '
      '<particles:day><red>the day</red></particles>\n'
      '&7and <particles:more>more</particles>',
    );
    expect(_spans(text), <String>['the day', 'more']);
  });

  test(
    'the layer with the highest priority gets its particles first',
    () async {
      final ScreenDriver screen = await ScreenDriver.open(
        host: await fixtureHost(
          kinds: const <WorkspaceDocKind>[WorkspaceDocKind.hologram],
        ),
      );
      final StageSituation now = StageSituation(
        ReadingContext(
          screen.session,
          screen.session.open!,
          screen.session.open!.store.readingOf(
            screen.session.open!.workspace.docs.single,
          ),
        ),
        ms: 0,
        tick: 0,
        eye: const Eye(Vector3.zero),
        models: WorldModels.none,
        memory: StageMemory(),
      );
      // Each of them alone has more points than one tick lets through.
      GlossParticleLayer layer(String id, int priority) =>
          GlossParticleLayer.fromJson(<String, Object?>{
            ...GlossParticleLayer(id: id).toJson(),
            'geometry': <String, Object?>{
              'type': 'filledPlane',
              'spacing': .05,
            },
            'emission': <String, Object?>{'pattern': 'steady'},
            'priority': priority,
          }, 0);
      List<int> births(List<int> priorities) => <int>[
        for (final ParticleSource source in particlesOf(
          'sign',
          now: now,
          layers: <GlossParticleLayer>[
            for (final (int index, int priority) in priorities.indexed)
              layer('$index', priority),
          ],
          frame: ParticleFrame(
            origin: Vec3.zero(),
            right: Vec3(1, 0, 0),
            up: Vec3(0, 1, 0),
            back: Vec3(0, 0, 1),
          ),
          targets: (_) => const <GlossParticleRect>[
            GlossParticleRect.plane(2, 2),
          ],
        ).whereType<ParticleSource>())
          source.births(0).length,
      ];
      expect(births(<int>[0, 0]), <int>[ConfigDefaults.particlesPerTick, 0]);
      expect(births(<int>[0, 5]), <int>[0, ConfigDefaults.particlesPerTick]);
    },
  );
}
