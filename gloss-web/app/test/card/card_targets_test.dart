/// What a particle layer of a card follows: the server counts everything that
/// it built, and the editor counts for the person.
library;

import 'package:gloss_editor/logic/cards/card_targets.dart';
import 'package:gloss_editor/logic/preview_card_scene.dart';
import 'package:gloss_editor/logic/preview_sim.dart';
import 'package:gloss_editor/model/preview_doc.dart';
import 'package:test/test.dart';

const Map<String, Object?> _panel = <String, Object?>{
  'type': 'panel',
  'x': 0,
  'y': 0,
  'width': 40,
  'height': 20,
  'color': '#FF336699',
};
const Map<String, Object?> _label = <String, Object?>{
  'type': 'label',
  'x': 0,
  'y': 20,
  'text': "'Hello'",
};

Map<String, Object?> _slots(int count) => <String, Object?>{
  'type': 'slot',
  'x': 'i * 20',
  'y': 0,
  'size': 18,
  'index': 'i',
  'repeat': <String, Object?>{'count': count},
};

Map<String, Object?> _card(
  List<Object?> elements, {
  bool framed = false,
  List<int> follows = const <int>[],
}) => <String, Object?>{
  'match': <String, Object?>{
    'blocks': <String>['CHEST'],
  },
  if (framed) 'card': <String, Object?>{'framed': true, 'title': "'Chest'"},
  'elements': elements,
  'particleLayers': <Object?>[
    for (final (int at, int number) in follows.indexed)
      <String, Object?>{
        'id': 'layer-$at',
        'target': <String, Object?>{
          'scope': 'component',
          'component': 'element-$number',
        },
      },
  ],
};

List<CardTargetSpot> _spots(Map<String, Object?> json) => cardTargetSpots(
  buildCardScene(HuiPreviewDoc.fromJson(json), PreviewSim('chest')),
);

List<Object?> _follows(
  Map<String, Object?> before,
  Map<String, Object?> after, [
  int? Function(int element)? placeOf,
]) => <Object?>[
  for (final Object? layer
      in cardTargetsFollowed(
            HuiPreviewDoc.fromJson(before),
            after,
            PreviewSim('chest'),
            placeOf: placeOf,
          )['particleLayers']!
          as List<Object?>)
    ((layer! as Map<String, Object?>)['target']!
        as Map<String, Object?>)['component'],
];

void main() {
  test('the frame counts first, and every copy counts', () {
    final List<CardTargetSpot> spots = _spots(
      _card(<Object?>[_label, _slots(3)], framed: true),
    );
    expect(
      <String?>[for (final CardTargetSpot spot in spots) spot.frameName],
      <String?>[
        'Border', 'Background', 'Tray', 'Title background', 'Title', //
        null, null, null, null,
      ],
    );
    expect(
      <(int?, int, int)>[
        for (final CardTargetSpot spot in spots.skip(5))
          (spot.element, spot.copy, spot.copies),
      ],
      <(int?, int, int)>[(0, 0, 1), (1, 0, 3), (1, 1, 3), (1, 2, 3)],
    );
    expect(spots[7].target, 'element-7');
    expect(cardTargetOf(spots, 'element-7'), spots[7]);
    expect(cardTargetOf(spots, 'element-9'), isNull);
    expect(cardTargetOf(spots, 'title'), isNull);
  });

  test('an element that moves keeps its particles', () {
    final Map<String, Object?> before = _card(
      <Object?>[_panel, _slots(3), _label],
      framed: true,
      follows: <int>[1, 5, 7, 9],
    );
    // The label goes to the top.
    final Map<String, Object?> after = <String, Object?>{
      ...before,
      'elements': <Object?>[_label, _panel, _slots(3)],
    };
    expect(_follows(before, after, (int at) => at == 2 ? 0 : at + 1), <String>[
      'element-1',
      'element-6',
      'element-8',
      'element-5',
    ]);
  });

  test('one that comes in before the others moves their numbers', () {
    final Map<String, Object?> before = _card(
      <Object?>[_slots(2), _label],
      follows: <int>[1, 2, 7],
    );
    final Map<String, Object?> after = <String, Object?>{
      ...before,
      'elements': <Object?>[_panel, _slots(2), _label],
    };
    expect(_follows(before, after, (int at) => at + 1), <String>[
      'element-2',
      'element-3',
      'element-7',
    ]);
  });

  test('the particles of a deleted element follow nothing', () {
    final Map<String, Object?> before = _card(
      <Object?>[_panel, _slots(2), _label],
      follows: <int>[0, 2, 3],
    );
    final Map<String, Object?> after = <String, Object?>{
      ...before,
      'elements': <Object?>[_slots(2), _label],
    };
    final List<Object?> now = _follows(
      before,
      after,
      (int at) => at == 0 ? null : at - 1,
    );
    expect(now, <String>['element-3', 'element-1', 'element-2']);
    expect(cardTargetOf(_spots(after), 'element-3'), isNull);
  });

  test('more copies and a new frame count as well', () {
    final Map<String, Object?> before = _card(
      <Object?>[_slots(2), _label],
      follows: <int>[1, 2],
    );
    expect(
      _follows(before, <String, Object?>{
        ...before,
        'elements': <Object?>[_slots(5), _label],
      }),
      <String>['element-1', 'element-5'],
    );
    expect(
      _follows(before, <String, Object?>{
        ...before,
        'elements': <Object?>[_slots(1), _label],
      }),
      <String>['element-0', 'element-1'],
    );
    expect(
      _follows(
        before,
        _card(<Object?>[_slots(2), _label], framed: true, follows: <int>[1, 2]),
      ),
      <String>['element-6', 'element-7'],
    );
  });
}
