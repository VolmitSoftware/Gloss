/// Block and item models as quads of a stage.
library;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/mc/assets/mc_model_json.dart';
import 'package:gloss_editor/mc/assets/mc_model_resolver.dart';
import 'package:gloss_editor/mc/assets/mc_uv.dart';
import 'package:gloss_editor/mc/mesh/block_quads.dart';
import 'package:gloss_editor/mc/mesh/item_mesh.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:test/test.dart';

import 'support/mesh_reading.dart';

const Map<String, List<double>> _allFaces = <String, List<double>>{
  'down': _whole,
  'up': _whole,
  'north': _whole,
  'south': _whole,
  'west': _whole,
  'east': _whole,
};
const List<double> _whole = <double>[0, 0, 16, 16];
const McUvRect _tile = McUvRect(0.25, 0.5, 0.375, 0.625);

McResolvedModel _model({
  Map<String, List<double>> faces = _allFaces,
  int turn = 0,
  McRotationJson? lean,
  String? shadedAs,
  String? cullface,
}) => McResolvedModel(
  id: 'block/test',
  elements: <McResolvedElement>[
    McResolvedElement(
      from: const <double>[0, 0, 0],
      to: const <double>[16, 16, 16],
      shadedAs: shadedAs,
      rotation: lean,
      faces: <String, McResolvedFace>{
        for (final MapEntry<String, List<double>> face in faces.entries)
          face.key: McResolvedFace(
            texture: 'block/stone',
            uv: face.value,
            rotation: turn,
            cullface: cullface == null ? null : face.key,
            tintIndex: face.key == 'up' ? 0 : null,
          ),
      },
    ),
  ],
  textures: const <String, String>{},
  display: const <String, McDisplayTransformJson>{},
  generated: false,
  entityBuiltin: false,
  layers: const <String>[],
);

List<BlockQuad> _quads(McResolvedModel model, {int turns = 0}) => mcBlockQuads(
  model,
  uv: (String id) => id == 'block/stone' ? _tile : null,
  tint: (int? at) => at == 0 ? 0xFF91BD59 : 0xFFFFFFFF,
  turns: turns,
);

McListPixels _square(int size, {int from = 0}) => McListPixels(16, 16, <int>[
  for (int y = 0; y < 16; y++)
    for (int x = 0; x < 16; x++)
      x >= from && x < from + size && y >= from && y < from + size ? 255 : 0,
]);

const McUvRect _sheet = McUvRect(0, 0, 1, 1);

void main() {
  group('a block', () {
    test('is six quads in its tile, and only the tinted face is tinted', () {
      final List<BlockQuad> quads = _quads(_model());
      expect(quads, hasLength(6));
      for (final BlockQuad quad in quads) {
        expect(quad.corners.toSet(), everyElement(isIn(<double>[0, 1])));
        for (int i = 0; i < 8; i += 2) {
          expect(quad.uvs[i], inInclusiveRange(0.25, 0.375));
          expect(quad.uvs[i + 1], inInclusiveRange(0.5, 0.625));
        }
        expect(
          quad.colour,
          quad.face == Face.up ? 0xFF91BD59 : 0xFFFFFFFF,
          reason: quad.face.name,
        );
      }
    });

    test('looks outwards on every side', () {
      final Mesh mesh = mcBlockMesh(_quads(_model()));
      for (final (Vector3 from, Vector3 to) in const <(Vector3, Vector3)>[
        (Vector3(2, .1, .1), Vector3(-1, 0, 0)),
        (Vector3(-2, .1, .1), Vector3(1, 0, 0)),
        (Vector3(.1, 2, .1), Vector3(0, -1, 0)),
        (Vector3(.1, .1, -2), Vector3(0, 0, 1)),
      ]) {
        // Half a block from the middle, so the nearest side is the first hit.
        expect(mesh.meets(Ray3(from, to)), closeTo(1.5, 1e-6));
      }
    });

    test('a face turns its texture like the client', () {
      List<double> first(int turn) => _quads(
        _model(
          faces: const <String, List<double>>{
            'up': <double>[0, 0, 8, 16],
          },
          turn: turn,
        ),
      ).single.uvs.sublist(0, 2);
      // The corner in the north west, from `BlockFaceUV.getShiftedIndex`.
      expect(first(0), <double>[0.25, 0.5]);
      expect(first(90), <double>[0.25, 0.625]);
      expect(first(180), <double>[0.3125, 0.625]);
      expect(first(270), <double>[0.3125, 0.5]);
    });

    test('a leaning cross still reaches the edges of its block', () {
      final List<BlockQuad> quads = _quads(
        _model(
          lean: const McRotationJson(
            origin: <double>[8, 8, 8],
            y: 45,
            rescale: true,
          ),
        ),
      );
      double widest = 0;
      for (final BlockQuad quad in quads) {
        for (int i = 0; i < 12; i += 3) {
          final double x = (quad.corners[i] - .5).abs();
          if (x > widest) widest = x;
        }
      }
      expect(widest, closeTo(1, 1e-9));
    });

    test('a quarter turn takes the faces and their neighbours along', () {
      final List<BlockQuad> still = _quads(_model(cullface: 'own'));
      final List<BlockQuad> turned = _quads(_model(cullface: 'own'), turns: 1);
      final int north = still.indexWhere((BlockQuad q) => q.face == Face.north);
      expect(turned[north].face, Face.east);
      expect(turned[north].cull, Face.east);
      for (int i = 0; i < 12; i += 3) {
        expect(turned[north].corners[i], closeTo(1, 1e-9));
      }
    });

    test('a model without shade is lit from above all around', () {
      expect(
        _quads(_model(shadedAs: 'up')).every((BlockQuad q) => !q.shaded),
        isTrue,
      );
    });

    test('a texture that is not in the pack is the magenta tile', () {
      final List<BlockQuad> quads = mcBlockQuads(
        _model(),
        uv: (String id) => null,
        tint: (int? at) => 0xFFFFFFFF,
      );
      expect(quads.first.uvs.toSet(), <double>{0});
    });
  });

  group('a flat item', () {
    test('without a pixel is nothing', () {
      expect(
        mcItemMesh(<McItemLayer>[McItemLayer(_square(0), _sheet)]).isEmpty,
        isTrue,
      );
    });

    test('is a sixteenth of a block thick, around its middle', () {
      final Mesh mesh = mcItemMesh(<McItemLayer>[
        McItemLayer(_square(16), _sheet),
      ]);
      expect(mesh.quadCount, 6);
      expect(mesh.bounds.min, const Vector3(-.5, -.5, -1 / 32));
      expect(mesh.bounds.max, const Vector3(.5, .5, 1 / 32));
    });

    test('has rims along its own edge', () {
      final Mesh mesh = mcItemMesh(<McItemLayer>[
        McItemLayer(_square(8, from: 4), _sheet),
      ]);
      expect(mesh.quadCount, 6);
      final Set<double> rims = <double>{
        for (final List<MeshCorner> quad in quadsOf(mesh))
          for (final MeshCorner corner in quad)
            if (corner.place.x.abs() < .5) (corner.place.x + .5) * 16,
      };
      expect(rims, <double>{4, 12});
    });

    test('has a rim at every edge that cannot be joined', () {
      final McListPixels board = McListPixels(16, 16, <int>[
        for (int y = 0; y < 16; y++)
          for (int x = 0; x < 16; x++) (x + y).isEven ? 255 : 0,
      ]);
      expect(
        mcItemMesh(<McItemLayer>[McItemLayer(board, _sheet)]).quadCount,
        128 * 4 + 2,
      );
    });

    test('keeps the order and the colour of its layers', () {
      final List<List<MeshCorner>> quads = quadsOf(
        mcItemMesh(<McItemLayer>[
          McItemLayer(_square(16), _sheet),
          McItemLayer(_square(4), _sheet, colour: 0xFFFF0000),
        ]),
      );
      expect(quads.first.first.colour, 0xFFFFFFFF);
      expect(quads.last.first.colour, 0xFFFF0000);
    });
  });

  group('a display', () {
    Vector3 shown(McDisplayTransformJson? how, Vector3 at) =>
        mcDisplayPoseMatrix(how).apply(at);

    test('scales, then turns, then moves, about the middle', () {
      final Vector3 at = shown(
        const McDisplayTransformJson(
          rotation: <double>[0, 180, 0],
          translation: <double>[0, 16, 0],
          scale: <double>[.5, .5, .5],
        ),
        const Vector3(.5, .5, .5),
      );
      expect((at - const Vector3(-.25, 1.25, -.25)).length, lessThan(1e-9));
      expect(shown(null, const Vector3(1, 2, 3)), const Vector3(1, 2, 3));
    });

    test('turns about z first, then y, then x', () {
      final Vector3 at = shown(
        const McDisplayTransformJson(rotation: <double>[90, 0, 90]),
        const Vector3(.5, .5, .5),
      );
      expect((at - const Vector3(-.5, -.5, .5)).length, lessThan(1e-9));
    });
  });
}
