/// The rows of a hologram, and when they change by themselves.
library;

import 'package:gloss_editor/logic/gloss_hologram_scene.dart';
import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

GlossHologramDoc _doc({List<String>? lines}) => GlossHologramDoc(
  anchor: GlossHologramAnchor(world: 'world', positionRaw: <num>[0, 64, 0]),
  lines: lines ?? <String>['&fone', '&7two'],
);

void main() {
  test('the stack metrics are the vanilla TextDisplay constants', () {
    expect(glossTextBlocksPerPixel, 1 / 40);
    expect(glossHologramLineHeightBlocks, 0.25);
  });

  test('mixed object lines reserve native rows without changing wire data', () {
    final GlossHologramDoc doc = _doc();
    doc.lines = <Object?>[
      'One\nTwo',
      <String, Object?>{'block': 'minecraft:gold_block', 'scale': .5},
      <String, Object?>{'entity': 'minecraft:zombie', 'scale': .5},
      'End',
      <String, Object?>{'head': 'Builder', 'show': false},
    ];
    final Map<String, dynamic> before = doc.toJson();
    final List<HologramPreviewLine> lines = hologramPreviewLines(
      doc,
      entityHeight: (_) => 1.95,
      entityWidth: (_) => .6,
    );
    expect(lines.map((HologramPreviewLine line) => line.rows), <int>[
      2,
      2,
      5,
      1,
    ]);
    expect(lines[1].centerY, closeTo(2.5 - .5 - .5 / 2, 1e-6));
    expect(lines[2].height, .975);
    final List<GlossLineRender> text = hologramRenderedLines(
      doc,
      entityHeight: (_) => 1.95,
      entityWidth: (_) => .6,
    );
    expect(text, hasLength(10));
    expect(text[0].plainText, 'One');
    expect(text[1].plainText, 'Two');
    expect(text.last.plainText, 'End');
    expect(doc.toJson(), before);
  });

  test(
    'scaled text reserves whole rows and leaves them blank in the stack',
    () {
      final GlossHologramDoc doc = _doc();
      doc.style.scaleY = 1.2;
      doc.lines = <Object?>[
        <String, Object?>{'text': 'Title', 'scale': 1.5},
        'Below',
      ];
      final List<HologramPreviewLine> lines = hologramPreviewLines(doc);
      const double row = .25 * 1.2;
      expect(lines[0].isScaledText, isTrue);
      expect(lines[1].isScaledText, isFalse);
      expect(lines.map((HologramPreviewLine line) => line.rows), <int>[2, 1]);
      expect(lines[0].centerY, closeTo(2 * row, 1e-6));
      expect(lines[0].height, closeTo(row * 1.5, 1e-6));
      final List<GlossLineRender> text = hologramRenderedLines(doc);
      expect(text.map((GlossLineRender line) => line.plainText), <String>[
        '',
        '',
        'Below',
      ]);
    },
  );

  test(
    'scaled box padding expands outside unchanged mixed row coordinates',
    () {
      final GlossHologramDoc doc = _doc();
      doc.style.scaleY = 1.5;
      doc.lines = <Object?>[
        'Title',
        <String, Object?>{'block': 'minecraft:amethyst_block', 'scale': .6},
        'End',
      ];
      final List<HologramPreviewLine> before = hologramPreviewLines(doc);
      doc.box.enabled = true;
      doc.box.padding = 6;
      doc.box.borderWidth = 1;
      expect(hologramBoxInsetBlocks(doc), closeTo(.2625, 1e-9));
      final List<HologramPreviewLine> boxed = hologramPreviewLines(doc);
      expect(
        boxed.map((HologramPreviewLine line) => line.centerY),
        before.map((HologramPreviewLine line) => line.centerY),
      );
      expect(boxed[1].centerY - boxed[1].height / 2, greaterThan(.375));
      expect(boxed[1].centerY + boxed[1].height / 2, lessThan(1.125));
      doc.box.enabled = false;
      expect(hologramBoxInsetBlocks(doc), 0);
    },
  );

  group('rendered lines and the animation gate', () {
    test('lines render in document order, top first', () {
      final List<GlossLineRender> lines = hologramRenderedLines(_doc());
      expect(lines, hasLength(2));
      expect(lines[0].plainText, 'one');
      expect(lines[1].plainText, 'two');
    });
  });
}
