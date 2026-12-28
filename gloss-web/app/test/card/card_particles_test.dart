/// What a particle layer of a card follows, as `ContainerPreview` works it out.
library;

import 'package:gloss_editor/logic/cards/card_particles.dart';
import 'package:gloss_editor/logic/gloss_particle_preview.dart';
import 'package:gloss_editor/logic/preview_card_scene.dart';
import 'package:gloss_editor/logic/preview_sim.dart';
import 'package:gloss_editor/model/particle_layer.dart';
import 'package:gloss_editor/model/preview_doc.dart';
import 'package:test/test.dart';

const double _pixel = 1 / 160;

PreviewCardScene _sceneOf(Map<String, Object?> json) => buildCardScene(
  HuiPreviewDoc.fromJson(<String, dynamic>{
    'match': <String, dynamic>{
      'blocks': <String>['CHEST'],
    },
    ...json,
  }),
  PreviewSim('chest'),
);

const Map<String, Object?> _panel = <String, Object?>{
  'type': 'panel',
  'x': 10,
  'y': 20,
  'width': 40,
  'height': 16,
  'color': '#FF336699',
};

const Map<String, Object?> _cells = <String, Object?>{
  'type': 'cell',
  'x': 'i * 20',
  'y': 0,
  'size': 8,
  'color': '#FFFFFFFF',
  'repeat': <String, Object?>{'count': 3},
};

GlossParticleLayer _at(String scope, {String? component, int? line}) =>
    GlossParticleLayer(
      target: GlossParticleTarget(
        scope: scope,
        component: component,
        line: line,
      ),
    );

List<GlossParticleRect> _targets(
  PreviewCardScene scene,
  GlossParticleLayer layer,
) => cardParticleTargets(scene, layer, pixel: _pixel);

void main() {
  test(
    'an element is counted in the built list, each turn of a repeat too',
    () {
      final PreviewCardScene bare = _sceneOf(<String, Object?>{
        'elements': <Object?>[_cells, _panel],
      });
      expect(bare.items, hasLength(4));
      final GlossParticleRect panel = _targets(
        bare,
        _at('component', component: 'element-3'),
      ).single;
      expect(panel.x, closeTo(10 * _pixel, 1e-9));
      expect(panel.width, closeTo(40 * _pixel, 1e-9));
      expect(panel.depth, _pixel);

      final PreviewCardScene framed = _sceneOf(<String, Object?>{
        'card': <String, Object?>{'framed': true},
        'elements': <Object?>[_cells, _panel],
      });
      final int frame = framed.items.length - 4;
      expect(frame, greaterThan(0));
      final GlossParticleRect same = _targets(
        framed,
        _at('component', component: 'element-${frame + 3}'),
      ).single;
      expect(same.width, closeTo(40 * _pixel, 1e-9));
      expect(
        _targets(framed, _at('component', component: 'element-99')),
        isEmpty,
      );
    },
  );

  test('the whole card goes from its rearmost layer to the front one', () {
    final GlossParticleRect all = _targets(
      _sceneOf(<String, Object?>{
        'elements': <Object?>[_cells, _panel],
      }),
      _at('projection'),
    ).single;
    expect(all.x - all.width / 2, closeTo(-10 * _pixel, 1e-9));
    expect(all.x + all.width / 2, closeTo(44 * _pixel, 1e-9));
    expect(all.y + all.height / 2, closeTo(28 * _pixel, 1e-9));
    expect(all.z, greaterThan(0));
  });

  test('a line is found on its label', () {
    final PreviewCardScene scene = _sceneOf(<String, Object?>{
      'elements': <Object?>[
        <String, Object?>{'type': 'label', 'x': 30, 'y': 5, 'text': "'Hello'"},
      ],
    });
    final GlossParticleRect line = _targets(scene, _at('line', line: 1)).single;
    expect(line.x, closeTo(30 * _pixel, .01));
    expect(line.y, closeTo(5 * _pixel, 1e-9));
    expect(
      line.height,
      closeTo(_targets(scene, _at('text')).single.height, 1e-9),
    );
    expect(_targets(scene, _at('line', line: 2)), isEmpty);
  });
}
