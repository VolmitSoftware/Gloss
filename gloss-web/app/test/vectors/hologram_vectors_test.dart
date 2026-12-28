import 'package:gloss_editor/logic/gloss_hologram_scene.dart';
import 'package:gloss_editor/logic/presentation_variants.dart';
import 'package:gloss_editor/logic/world/hologram_box_layout.dart';
import 'package:gloss_editor/logic/world/hologram_view.dart';
import 'package:gloss_editor/model/gloss_hologram.dart';
import 'package:test/test.dart';

import 'cases.dart';

typedef _Bounds = ({double width, double height, double depth});

/// As in the test of the plugin, where these come from the server.
const Map<String, _Bounds> _creatures = <String, _Bounds>{
  'minecraft:chicken': (width: 0.5, height: 0.9375, depth: 0.75),
  'minecraft:cow': (width: 0.9, height: 1.4, depth: 0.9),
  'minecraft:pig': (width: 0.9, height: 0.9, depth: 0.9),
};

void main() {
  vectors('hologram-rows', (VectorCase row) {
    final List<HologramPreviewLine> lines = hologramPreviewLines(
      GlossHologramDoc.fromJson(<String, Object?>{
        'schemaVersion': 3,
        'revision': 1,
        'anchor': <String, Object?>{
          'world': 'world',
          'position': <int>[0, 64, 0],
        },
        'style': <String, Object?>{'scaleY': row['textScaleY']},
        'lines': row['lines'],
      }),
      entityHeight: (String entity) => _creatures[entity]!.height,
      entityWidth: (String entity) => _creatures[entity]!.width,
      entityDepth: (String entity) => _creatures[entity]!.depth,
    );
    final List<VectorCase> placed = rowsOf(row['placed']);
    expect(lines, hasLength(placed.length));
    for (final (int index, VectorCase wanted) in placed.indexed) {
      final HologramPreviewLine line = lines[index];
      expect(line.rows, wanted['rows'], reason: 'rows of line $index');
      expect(line.centerY, near(wanted['centerY']), reason: 'line $index');
      if (!line.isText) {
        expect(line.height, near(wanted['objectHeight']));
      }
    }
  });

  vectors('hologram-box', (VectorCase row) {
    final HologramBoxLayout box = HologramBoxLayout.of(
      row['text']! as String,
      lineWidth: whole(row['lineWidth']),
      padding: whole(row['padding']),
      border: whole(row['borderWidth']),
    );
    expect(<String, int>{
      'textWidth': box.textWidth,
      'textHeight': box.textHeight,
      'panelWidth': box.panelWidth,
      'panelHeight': box.panelHeight,
      'frameWidth': box.frameWidth,
      'frameHeight': box.frameHeight,
    }, row['layout']);
    bool seen(String key) => !(row[key]! as String).startsWith('#00');
    expect(
      <VectorCase>[
        for (final HologramBoxPart part in <HologramBoxPart>[
          if (seen('background')) box.panel,
          if (seen('border')) ...box.edges,
        ])
          <String, Object?>{
            'x': part.x,
            'y': part.y,
            'width': part.width,
            'height': part.height,
          },
      ],
      <VectorCase>[
        for (final VectorCase part in rowsOf(row['parts']))
          <String, Object?>{...part}..remove('color'),
      ],
    );
  });

  vectors('hologram-pages', (VectorCase row) {
    expect(
      hologramPage(
        texts(row['pages']),
        row['current'] as String?,
        row['target'] as String?,
      ),
      row['page'],
    );
  });

  vectors('hologram-range', (VectorCase row) {
    expect(displayViewRange(number(row['blocks'])), near(row['multiplier']));
  });

  vectors('hologram-presentation', (VectorCase row) {
    final List<double> given = numbers(row['given']);
    final DisplayPose shown = DisplayPose(
      scaleX: given[0],
      scaleY: given[1],
      scaleZ: given[2],
      turnX: given[3],
      turnY: given[4],
      turnZ: given[5],
      opacity: given[6],
    );
    final VectorCase wanted = objectOf(row['shown']);
    expect(shown.scaleX, near(wanted['scaleX']));
    expect(shown.scaleY, near(wanted['scaleY']));
    expect(shown.scaleZ, near(wanted['scaleZ']));
    expect(shown.turnX, near(wanted['rotationXDegrees']));
    expect(shown.turnY, near(wanted['rotationYDegrees']));
    expect(shown.turnZ, near(wanted['rotationZDegrees']));
    expect(shown.opacity, near(wanted['opacity']));
  });

  vectors('hologram-looks', (VectorCase row) {
    expect(
      resolvePresentationVariant(
            GlossHologramDoc.fromJson(row['document']).variants,
            scope: viewer(number(row['health'])),
          )?.id ??
          '',
      row['look'],
    );
  });
}
