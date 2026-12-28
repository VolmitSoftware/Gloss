library;

import 'package:gloss_editor/logic/real_drop_labels.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

void main() {
  group('material names match DropNameFormatter.materialName', () {
    for (final (String material, String name) in <(String, String)>[
      ('DIAMOND_SWORD', 'Diamond Sword'),
      ('COBBLESTONE', 'Cobblestone'),
      ('OAK_LOG', 'Oak Log'),
      ('HEART_OF_THE_SEA', 'Heart of the Sea'),
      ('MUSIC_DISC_13', 'Music Disc 13'),
      ('LILY_OF_THE_VALLEY', 'Lily of the Valley'),
      ('JACK_O_LANTERN', "Jack o'Lantern"),
    ]) {
      test('$material is $name', () {
        expect(glossDropMaterialName(material), name);
      });
    }
  });

  test('an authored name overrides the material name, keyed without case', () {
    final GlossRealDropLabels labels = GlossRealDropLabels(
      names: <String, String>{' cobblestone ': '&7Cobble', 'STONE': '  '},
    );
    expect(glossDropTypeName(labels, 'COBBLESTONE'), '&7Cobble');
    expect(glossDropTypeName(labels, 'STONE'), 'Stone');
    expect(glossDropTypeName(labels, 'OAK_LOG'), 'Oak Log');
  });

  test('an item display name wins by default with an explicit opt-out', () {
    final GlossRealDropLabels labels = GlossRealDropLabels(
      names: <String, String>{'DIAMOND_SWORD': 'Blade'},
    );
    expect(
      glossDropTypeName(labels, 'DIAMOND_SWORD', displayName: '&bExcalibur'),
      '&bExcalibur',
    );
    expect(
      glossDropTypeName(labels, 'DIAMOND_SWORD', displayName: ' '),
      'Blade',
    );
    labels.useItemDisplayNames = false;
    expect(
      glossDropTypeName(labels, 'DIAMOND_SWORD', displayName: '&bExcalibur'),
      'Blade',
    );
  });

  test('a named core uses its name instead of Firework Star', () {
    expect(
      glossDropLabel(
        GlossRealDropLabels(),
        material: 'FIREWORK_STAR',
        count: 1,
        displayName: 'Angler Core',
      ),
      '&71x Angler Core',
    );
  });

  test('the label replaces every placeholder and always renders the count', () {
    final GlossRealDropLabels labels = GlossRealDropLabels();
    expect(
      glossDropLabel(labels, material: 'COBBLESTONE', count: 1),
      '&71x Cobblestone',
    );
    labels.format = '{count} {type} {count} {other}';
    expect(
      glossDropLabel(labels, material: 'OAK_LOG', count: 3),
      '3 Oak Log 3 {other}',
    );
  });

  group('a bundle', () {
    const List<DropContent> inside = <DropContent>[
      ('DIRT', 8),
      ('TORCH', 12),
      ('DIRT', 32),
      ('COOKIE', 3),
      ('ARROW', 3),
    ];
    String label(GlossRealDropLabels labels) => glossDropLabel(
      labels,
      material: 'BUNDLE',
      count: 1,
      contents: inside,
    );

    test('has a line for the largest of what is inside', () {
      expect(label(GlossRealDropLabels()).split('\n'), <String>[
        '&eBundle &8(&e58 items&8)',
        '&7- &f40x Dirt',
        '&7- &f12x Torch',
        '&7- &f3x Arrow',
        '&8+1 more',
      ]);
    });

    test('or one line with all of it', () {
      final GlossRealDropLabels labels = GlossRealDropLabels();
      labels.bundle
        ..vertical = false
        ..entryLimit = 2;
      expect(
        label(labels),
        '&7Bundle &8(&758 items&8): &740x Dirt&8, &712x Torch&8, &7+2 more',
      );
    });

    test('empty it is an item like any other', () {
      expect(
        glossDropLabel(GlossRealDropLabels(), material: 'BUNDLE', count: 1),
        '&71x Bundle',
      );
    });
  });

  test('a blank format renders the shipped default', () {
    final GlossRealDropLabels labels = GlossRealDropLabels(format: '  ');
    expect(
      glossDropLabel(labels, material: 'OAK_LOG', count: 32),
      '&732x Oak Log',
    );
  });
}
