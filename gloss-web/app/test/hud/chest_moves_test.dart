/// A chest that gets more rows and other places for its items by hand.
library;

import 'package:gloss_editor/kinds/inventory/chest_moves.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:test/test.dart';

const Map<String, Object?> _shop = <String, Object?>{
  'resolution': '9x3',
  'mask': <Object?>['#########', '#a  l  b#'],
  'keys': <String, Object?>{},
  'slots': <String, Object?>{'0': 'sword', '20': 'door'},
  'list': <String, Object?>{'area': 'l'},
  'variants': <Object?>[
    <String, Object?>{
      'id': 'vip',
      'presentation': <String, Object?>{
        'slots': <String, Object?>{'26': 'crown'},
      },
    },
  ],
};

void main() {
  group('rows', () {
    test('more of them leave everything where it is', () {
      expect(chestWithRows(_shop, 6), <String, Object?>{
        ..._shop,
        'resolution': '9x6',
      });
    });

    test('fewer of them take what is below, also from the looks', () {
      final Map<String, Object?> small = chestWithRows(_shop, 1);
      expect(small['mask'], <Object?>['#########']);
      expect(small['slots'], <String, Object?>{'0': 'sword'});
      expect(
        const JsonPath('variants[0].presentation.slots').read(small),
        isEmpty,
      );
    });

    test('the list keeps its row', () {
      expect(fewestRows(_shop), 2);
      expect(fewestRows(const <String, Object?>{}), 1);
    });

    test('a file that names no size gets one', () {
      expect(chestWithRows(const <String, Object?>{}, 4)['resolution'], '9x4');
    });
  });

  group('two slots', () {
    Map<String, Object?> swap(int from, int to, {JsonPath? holder}) =>
        chestExchanged(
          _shop,
          from,
          to,
          columns: 9,
          holder: holder ?? JsonPath.document,
        );

    test('of the mask change their letters', () {
      expect(swap(10, 16)['mask'], <Object?>['#########', '#b  l  a#']);
      expect(swap(10, 16)['slots'], _shop['slots']);
    });

    test('with an item of their own change it, and nothing else', () {
      final Map<String, Object?> next = swap(0, 20);
      expect(next['slots'], <String, Object?>{'0': 'door', '20': 'sword'});
      expect(next['mask'], _shop['mask']);
    });

    test('one with an item and one of the mask change both', () {
      final Map<String, Object?> next = swap(0, 10);
      expect(next['slots'], <String, Object?>{'20': 'door', '10': 'sword'});
      expect(next['mask'], <Object?>['a########', '##  l  b#']);
    });

    test('below the mask get their row', () {
      expect(swap(10, 25)['mask'], <Object?>[
        '#########',
        '#   l  b#',
        '       a ',
      ]);
    });

    test('of a look leave the document alone', () {
      const JsonPath holder = JsonPath('variants[0].presentation');
      final Map<String, Object?> next = swap(26, 10, holder: holder);
      expect(next['mask'], _shop['mask']);
      expect(next['slots'], _shop['slots']);
      expect(holder.read(next), <String, Object?>{
        'slots': <String, Object?>{'10': 'crown'},
        'mask': <Object?>['#########', '#   l  b#', '        a'],
      });
    });
  });

  test('there and back is the same file', () {
    for (int from = 0; from < 18; from++) {
      for (int to = 0; to < 18; to++) {
        if (from == to) continue;
        Map<String, Object?> next = _shop;
        for (int i = 0; i < 2; i++) {
          next = chestExchanged(next, from, to, columns: 9);
        }
        expect(next, _shop, reason: '$from and $to');
      }
    }
  });
}
