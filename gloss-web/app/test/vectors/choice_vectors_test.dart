/// Which document, and which of its looks, a player meets.
library;

import 'package:gloss_editor/logic/preview_sim.dart';
import 'package:gloss_editor/logic/preview_variant_resolver.dart';
import 'package:gloss_editor/logic/surface_selection.dart';
import 'package:gloss_editor/logic/tablist_selection.dart';
import 'package:gloss_editor/logic/world_choice.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

import 'cases.dart';

void main() {
  _documents();
  _looks();
  _bossBars();
  _channels();
  _cards();
}

void _documents() {
  void topic(String name, DocumentClaim? Function(VectorCase document) read) =>
      vectors(name, (VectorCase row) {
        expect(
          chosenDocument(
            <String, DocumentClaim>{
              for (final MapEntry<String, Object?> document in objectOf(
                row['documents'],
              ).entries)
                document.key: ?read(objectOf(document.value)),
            },
            viewer(
              number(row['health']),
              permissions: texts(row['permissions'] ?? <Object?>[]).toSet(),
            ),
          ),
          row['chosen'],
        );
      });

  topic('nameplate-choice', (VectorCase document) {
    final GlossNameplateDoc plate = GlossNameplateDoc.fromJson(document);
    return selectClaim(plate.select, plate.extras['show']);
  });
  topic('nametag-choice', (VectorCase document) {
    final GlossNametagDoc tag = GlossNametagDoc.fromJson(document);
    return selectClaim(tag.select, tag.extras['show']);
  });
  topic('board-choice', (VectorCase document) {
    final GlossScoreboardDoc board = GlossScoreboardDoc.fromJson(document);
    return (
      priority: board.select.priority,
      when: board.select.when,
      show: board.extras['show'],
      permission: '',
    );
  });
  topic(
    'surface-choice',
    (VectorCase document) =>
        surfaceClaim(GlossSurfaceDoc.fromJson(_surface(document))),
  );
}

/// The editor asks for the block that the plugin fills in itself.
VectorCase _surface(VectorCase document) => <String, Object?>{
  'select': <String, Object?>{'priority': 0, 'when': 'false'},
  ...document,
};

void _looks() {
  void topic(
    String name,
    String? Function(VectorCase row, VectorCase document) read,
  ) => vectors(name, (VectorCase row) {
    expect(read(row, objectOf(row['document'])) ?? '', row['look']);
  });

  topic(
    'nameplate-looks',
    (VectorCase row, VectorCase document) =>
        chosenDocument(<String, DocumentClaim>{
          for (final GlossNameplateVariant look in GlossNameplateDoc.fromJson(
            document,
          ).variants)
            look.id: (
              priority: look.priority,
              when: look.when,
              show: null,
              permission: look.permission,
            ),
        }, viewer(number(row['health']))),
  );
  topic(
    'nametag-looks',
    (VectorCase row, VectorCase document) =>
        chosenDocument(<String, DocumentClaim>{
          for (final GlossNametagVariant look in GlossNametagDoc.fromJson(
            document,
          ).variants)
            look.id: (
              priority: look.priority,
              when: look.when,
              show: null,
              permission: look.permission,
            ),
        }, viewer(number(row['health']))),
  );
  topic(
    'surface-looks',
    (VectorCase row, VectorCase document) => glossResolveSurfaceVariantId(
      GlossSurfaceDoc.fromJson(_surface(document)),
      context: viewer(number(row['health'])),
    ),
  );
  topic('tab-looks', (VectorCase row, VectorCase document) {
    final GlossTablistDoc tab = GlossTablistDoc.fromJson(<String, Object?>{
      for (final String part in <String>['headerFooter', 'listNames'])
        part: <String, Object?>{
          'enabled': true,
          'presentation': <String, Object?>{},
        },
      ...document,
    });
    return row['part'] == 'headerFooter'
        ? glossResolveTablistHeaderFooter(
            tab,
            viewer(number(row['health'])),
          ).header
        : glossResolveTablistListName(
            tab,
            viewer(number(row['health'])),
          ).format;
  });
}

void _bossBars() => vectors('surface-groups', (VectorCase row) {
  expect(
    chosenBossBars(
      <String, GlossSurfaceDoc>{
        for (final MapEntry<String, Object?> bar in objectOf(
          row['documents'],
        ).entries)
          bar.key: GlossSurfaceDoc.fromJson(_surface(objectOf(bar.value))),
      },
      viewer(number(row['health'])),
      taken: texts(row['taken']).toSet(),
    ),
    row['chosen'],
  );
});

void _channels() {
  GlossChannelDoc channel(
    String name, {
    bool standard = false,
    int priority = 0,
    String permission = '',
    List<String> aliases = const <String>[],
    Object? show,
  }) => GlossChannelDoc.fromJson(<String, Object?>{
    'schemaVersion': 2,
    'revision': 1,
    'format': 'x',
    'show': ?show,
    'channel': <String, Object?>{
      'name': name,
      'default': standard,
      'priority': priority,
      'permission': permission,
      'aliases': aliases,
    },
  });

  vectors('channel-choice', (VectorCase row) {
    expect(
      activeChannel(<String, GlossChannelDoc>{
        for (final MapEntry<String, Object?> document in objectOf(
          row['documents'],
        ).entries)
          document.key: GlossChannelDoc.fromJson(document.value),
      }, viewer(20)),
      row['chosen'],
    );
  });

  test('a chosen channel counts while its writer may use it', () {
    final Map<String, GlossChannelDoc> channels = <String, GlossChannelDoc>{
      'global': channel('global', standard: true),
      'staff': channel('staff', permission: 'gloss.staff'),
      'hurt': channel('hurt', show: 'viewer.health < 10'),
    };
    String? active(String chosen, double health, [String? permission]) =>
        activeChannel(
          channels,
          viewer(health, permissions: <String>{?permission}),
          chosen: chosen,
        );
    expect(active('staff', 20), 'global');
    expect(active('staff', 20, 'gloss.staff'), 'staff');
    expect(active('hurt', 20), 'global');
    expect(active('hurt', 4), 'hurt');
    expect(active('gone', 20), 'global');
  });

  test('a channel that asks for a taken name does not load', () {
    final Map<String, GlossChannelDoc> channels = <String, GlossChannelDoc>{
      'zz': channel('other', priority: -9, aliases: <String>['G']),
      'aa': channel('global', priority: 5, aliases: <String>['g']),
    };
    expect(activeChannel(channels, viewer(20)), 'aa');
  });
}

void _cards() {
  final Map<String, HuiPreviewDoc> cards = <String, HuiPreviewDoc>{
    for (final MapEntry<String, Object?> card in objectOf(
      readCases('card-choice').first['documents'],
    ).entries)
      card.key: HuiPreviewDoc.fromJson(card.value),
  };
  vectors('card-choice', (VectorCase row) {
    if (row.containsKey('documents')) return;
    if (row['special'] case final String special) {
      expect(specialCard(cards, special), row['card']);
      return;
    }
    String? named(String key) =>
        (row[key] as String?)?.split(':').last.toUpperCase();
    final String? block = named('block'), entity = named('entity');
    final String? card = chosenCard(
      cards,
      block: block,
      entity: entity,
      holdsItems: row['holder'] == true,
    );
    expect(card, row['card']);
    if (card == null) return;
    final Map<String, Object?> vars = PreviewSim.parseVars(
      previewVarsForMaterial(
        cards[card]!,
        block ?? entity,
        entity: block == null,
      ),
    );
    final VectorCase wanted = objectOf(row['vars']);
    expect(vars.keys.toSet(), wanted.keys.toSet());
    for (final MapEntry<String, Object?> value in wanted.entries) {
      expect(
        vars[value.key],
        value.value is num ? near(value.value) : value.value,
        reason: value.key,
      );
    }
  });
}
