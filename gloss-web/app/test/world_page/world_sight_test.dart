import 'dart:convert';

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_documents.dart';
import 'package:gloss_editor/world/world_places.dart';
import 'package:gloss_editor/world/world_sight.dart';
import 'package:test/test.dart';

import 'world_fixture.dart';

String _board(int priority, {Object show = true, Object when = true}) =>
    jsonEncode(<String, Object?>{
      'schemaVersion': 2,
      'show': show,
      'select': <String, Object?>{'priority': priority, 'when': when},
      'presentation': <String, Object?>{
        'title': 'Board',
        'lines': <Object?>[
          <String, Object?>{'text': 'a'},
        ],
      },
      'variants': <Object?>[],
    });

String _hologram(double x, {String world = 'world', int view = 48}) =>
    jsonEncode(<String, Object?>{
      'schemaVersion': 3,
      'show': true,
      'viewDistance': view,
      'anchor': <String, Object?>{
        'world': world,
        'position': <double>[x, 70, 0],
      },
      'pages': <Object?>[
        <String, Object?>{
          'lines': <Object?>['one'],
        },
      ],
    });

String _tag(int priority, {String permission = '', Object show = true}) =>
    jsonEncode(<String, Object?>{
      'schemaVersion': 1,
      'show': show,
      'select': <String, Object?>{
        'priority': priority,
        'when': 'true',
        'permission': permission,
      },
      'presentation': <String, Object?>{'prefix': 'x '},
      'variants': <Object?>[],
    });

void main() {
  late EditorStore store;
  final Sample viewer = Sample();
  late WorldSight sight;

  WorldSight look(
    Iterable<ExampleDocument> documents, {
    List<SeenPerson> people = const <SeenPerson>[],
    String? near,
  }) {
    store = storeOf(documents);
    addTearDown(store.dispose);
    final WorldDocuments read = WorldDocuments(store);
    final WorldPlaces places = WorldPlaces.of(
      read.all.map(WrittenPlace.of).nonNulls,
      world: viewer.world,
      near: near,
    );
    return sight = WorldSight.of(
      read,
      SightView(
        viewer: viewer,
        places: places,
        eyes: places.start + const Vector3(0, 1.62, 0),
        people: people,
      ),
    );
  }

  Sighting of(String kind, String name) => sight.all.firstWhere(
    (Sighting it) =>
        it.reading.type.kind.name == kind && it.reading.runtimeId == name,
  );

  (SightState, String) said(String kind, String name) {
    final Sighting it = of(kind, name);
    return (it.state, it.reason);
  }

  setUp(viewer.reset);

  test('every document of the example set has a line in the list', () {
    look(ExampleSet.documents);
    expect(sight.all, hasLength(ExampleSet.documents.length));
    expect(sight.sidebar!.runtimeId, 'showcase');
    expect(sight.title!.runtimeId, 'title');
    expect(sight.bossBars.single.runtimeId, 'bossbar');
    expect(sight.holograms.map((it) => it.runtimeId), hasLength(2));
    expect(sight.markers, hasLength(1));
    final List<SightState> order = <SightState>[
      for (final Sighting it in sight.all) it.state,
    ];
    expect(
      order,
      orderedEquals(order.toList()..sort((a, b) => a.index - b.index)),
    );
  });

  test('the menu of a panel stands where the panel does', () {
    look(ExampleSet.documents);
    final Sighting menu = of('menu', 'panel-showcase');
    expect(menu.state, SightState.shown);
    expect(menu.reason, 'On the panel garden-demo');
    expect(menu.place, of('panel', 'garden-demo').place);
  });

  test('a lower priority says who is before it', () {
    look(<ExampleDocument>[
      ('scoreboard', 'high', _board(5)),
      ('scoreboard', 'low', _board(1)),
      ('scoreboard', 'same', _board(5)),
    ]);
    expect(said('scoreboard', 'high').$1, SightState.shown);
    expect(said('scoreboard', 'low').$2, 'Lower priority than high');
    expect(said('scoreboard', 'same').$2, 'Same priority as high');
  });

  test('a condition offers the value of the sample that makes it true', () {
    look(<ExampleDocument>[
      ('scoreboard', 'hurt', _board(1, when: 'viewer.health < 10')),
    ]);
    final Sighting it = of('scoreboard', 'hurt');
    expect(it.reason, 'Condition is false');
    expect(it.remedy!.label, 'Health 9');
    (it.remedy! as SampleRemedy).change.apply(viewer);
    expect(viewer.health, 9);
  });

  test('what the file itself keeps away is switched on in the file', () {
    look(<ExampleDocument>[
      ('scoreboard', 'off', _board(1, show: false)),
      ('scoreboard', 'never', _board(1, when: false)),
    ]);
    expect(said('scoreboard', 'off').$2, 'Switched off');
    expect(
      (of('scoreboard', 'off').remedy! as DocumentRemedy).path.text,
      'show',
    );
    expect(
      (of('scoreboard', 'never').remedy! as DocumentRemedy).path.text,
      'select.when',
    );
  });

  test('another world and a long way have a way there', () {
    look(<ExampleDocument>[
      ('hologram', 'a', _hologram(0)),
      ('hologram', 'b', _hologram(4)),
      ('hologram', 'far', _hologram(132)),
      ('hologram', 'nether', _hologram(0, world: 'world_nether')),
    ]);
    expect(of('hologram', 'a').state, SightState.shown);
    expect(said('hologram', 'far').$2, endsWith('blocks away'));
    expect(of('hologram', 'far').remedy, isA<TravelRemedy>());
    expect(said('hologram', 'nether').$2, 'In world_nether');
    expect(of('hologram', 'nether').remedy, isA<TravelRemedy>());
  });

  test('a tag is for whom it fits, and a nameplate takes its place', () {
    final Sample staff = Sample()..permissions = const <String>{'tag.staff'};
    final List<SeenPerson> people = <SeenPerson>[
      (key: 'alex', scope: Sample().condition(), feet: Vector3.zero),
      (key: 'morgan', scope: staff.condition(), feet: const Vector3(2, 0, 0)),
    ];
    final List<ExampleDocument> tags = <ExampleDocument>[
      ('nametag', 'all', _tag(0)),
      ('nametag', 'staff', _tag(5, permission: 'tag.staff')),
      ('nametag', 'nobody', _tag(9, permission: 'tag.owner')),
    ];
    look(tags, people: people);
    expect(sight.nametags['alex']!.runtimeId, 'all');
    expect(sight.nametags['morgan']!.runtimeId, 'staff');
    expect(of('nametag', 'staff').place, const Vector3(2, 0, 0));
    expect(said('nametag', 'nobody').$2, 'Needs tag.owner');

    look(<ExampleDocument>[
      ...tags,
      (
        'nameplate',
        'plate',
        jsonEncode(<String, Object?>{
          'schemaVersion': 1,
          'show': true,
          'select': <String, Object?>{'priority': 0, 'when': 'true'},
          'presentation': <String, Object?>{
            'lines': <Object?>[
              <String, Object?>{'text': 'x'},
            ],
          },
          'variants': <Object?>[],
        }),
      ),
    ], people: people);
    expect(said('nametag', 'all').$2, 'Behind the nameplate plate');
  });

  test('somebody writes in one channel, and a press takes another', () {
    look(ExampleSet.documents);
    expect(sight.channel!.runtimeId, 'global');
    expect(of('channel', 'global').state, SightState.shown);
  });

  test('a file that cannot be read says so', () {
    look(const <ExampleDocument>[
      ('scoreboard', 'broken', '{"schemaVersion":2,"presentation":7}'),
    ]);
    expect(said('scoreboard', 'broken').$2, 'This file cannot be read');
    expect(sight.sidebar, isNull);
  });

  test('only the nearest markers show at once', () {
    look(<ExampleDocument>[
      for (int at = 0; at < 13; at++)
        (
          'marker',
          'm${'$at'.padLeft(2, '0')}',
          jsonEncode(<String, Object?>{
            'schemaVersion': 1,
            'show': true,
            'anchor': <String, Object?>{
              'world': 'world',
              'x': at,
              'y': 70,
              'z': 0,
            },
            'label': 'm',
          }),
        ),
    ]);
    expect(sight.markers, hasLength(12));
    expect(
      sight.all.where((Sighting it) => it.reason == 'Only 12 at once'),
      hasLength(1),
    );
  });
}
