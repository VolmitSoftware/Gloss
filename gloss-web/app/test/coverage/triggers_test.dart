/// Every trigger of the plugin starts a behavior in the World, by what a
/// player does there or with Run, and each of its options holds it back.
library;

import 'dart:convert';
import 'dart:io';

import 'package:block_stage/block_stage.dart' show Vector3;
import 'package:gloss_editor/kinds/behavior/trigger_kind.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart' show HudSpot;
import 'package:gloss_editor/stage/hud/hud_view.dart' show HudPress;
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_cast.dart' show WorldRegion;
import 'package:gloss_editor/world/world_run.dart';
import 'package:gloss_editor/world/world_wall.dart' show BlockCell;
import 'package:mcp_link/mcp_link.dart' show Json;
import 'package:test/test.dart';

import '../support/gloss_repository.dart' show glossRepositoryFilePath;
import '../support/language_filters.dart';
import '../world_page/played.dart';
import '../world_page/played_world.dart';
import 'plugin_fields.dart';

const String _said = 'It ran';
const List<Object?> _says = <Object?>[
  <String, Object?>{'type': 'message', 'message': _said},
];

/// The document `tells`, whose entry waits for [trigger] with [options].
ExampleDocument _entry(
  TriggerKind trigger,
  Json options, {
  Json document = const <String, Object?>{},
  List<Object?> actions = _says,
}) => (
  'behavior',
  'tells',
  jsonEncode(<String, Object?>{
    'schemaVersion': 2,
    'revision': 1,
    'enabled': true,
    ...document,
    'on': <Object?>[
      <String, Object?>{'trigger': trigger.key, ...options, 'do': actions},
    ],
  }),
);

/// What a player does until [trigger] happens. Null for what nobody can do
/// there: the button Run stands in for it.
void Function(Played)? _deed(TriggerKind trigger) => switch (trigger) {
  TriggerKind.join || TriggerKind.firstJoin => (Played it) {},
  TriggerKind.interval => (Played it) => it.step(25),
  TriggerKind.quit ||
  TriggerKind.respawn ||
  TriggerKind.death ||
  TriggerKind.serverStart => null,
  TriggerKind.damage => (Played it) => _hit(it, 1),
  TriggerKind.kill => (Played it) => _hit(it, 6),
  TriggerKind.chat => (Played it) => it.run.say('hello there'),
  TriggerKind.command => (Played it) => it.run.say('/cover'),
  TriggerKind.blockBreak => (Played it) {
    _place(it);
    it.run.breakBlock(_cell);
  },
  TriggerKind.blockPlace => _place,
  TriggerKind.drop => _throw,
  TriggerKind.pickup => (Played it) {
    _throw(it);
    it.run.walk.stand(it.run.items.lying.last.placeAt(it.run.now + 40));
    it.step(45);
  },
  TriggerKind.worldChange => (
    Played it,
  ) => it.session.sample.world = 'world_nether',
  TriggerKind.regionEnter => _enter,
  TriggerKind.regionLeave => (Played it) {
    _enter(it);
    it.run.walk.stand(const Vector3(200, 0, 200));
    it.step();
  },
  TriggerKind.menuOpen => (Played it) => it.run.say('/list'),
  TriggerKind.menuClose => (Played it) {
    it.run
      ..say('/list')
      ..closeTop();
  },
  // See [_press].
  TriggerKind.menuClick || TriggerKind.inventoryClick => (Played it) {},
  TriggerKind.emit => (Played it) => it.run.say('/first'),
};

const int _slot = 4;
const Json _button = <String, Object?>{
  'type': 'button',
  'icon': <String, Object?>{'type': 'item', 'item': 'minecraft:diamond'},
  'actions': <Object?>[
    <String, Object?>{'type': 'message', 'message': 'Pressed'},
  ],
};

final ExampleDocument _menu = (
  'menu',
  'list',
  jsonEncode(<String, Object?>{
    'offset': <double>[0, 0, 3],
    'components': <Object?>[
      <String, Object?>{
        'id': 'details',
        'offset': <double>[0, 0, 0],
        'data': _button,
      },
    ],
  }),
);

final ExampleDocument _chest = (
  'inventory',
  'chest',
  jsonEncode(<String, Object?>{
    'schemaVersion': 1,
    'revision': 1,
    'show': true,
    'title': 'Chest',
    'resolution': '9x1',
    'slots': <String, Object?>{'$_slot': _button},
  }),
);

const BlockCell _cell = (x: 20, y: 0, z: 20);

void _place(Played it) {
  it.run
    ..isBound = false
    ..items.slot = 2
    ..placeBlock(_cell);
}

void _hit(Played it, int times) {
  it.run.isBound = false;
  for (int at = 0; at < times; at++) {
    it.run.hit('pig');
    it.step(12);
  }
}

void _throw(Played it) {
  it.run.items.slot = 1;
  it.run.throwItem();
}

void _enter(Played it) {
  it.step();
  it.run.walk.stand(
    it.run.cast.regions
        .firstWhere((WorldRegion region) => region.name == 'spawn')
        .middle,
  );
  it.step();
}

/// What an entry has to name, and for each option a value that waits for
/// something else.
({Json fits, Json misses}) _options(TriggerKind trigger) => switch (trigger) {
  TriggerKind.chat => (
    fits: <String, Object?>{'pattern': 'hello'},
    misses: <String, Object?>{'pattern': 'goodbye'},
  ),
  TriggerKind.command => (
    fits: <String, Object?>{'name': 'cover'},
    misses: <String, Object?>{'name': 'other'},
  ),
  TriggerKind.emit => (
    fits: <String, Object?>{'name': 'opened'},
    misses: <String, Object?>{'name': 'closed'},
  ),
  TriggerKind.blockBreak || TriggerKind.blockPlace => (
    fits: <String, Object?>{'material': 'minecraft:cobblestone'},
    misses: <String, Object?>{'material': 'minecraft:gold_ore'},
  ),
  TriggerKind.pickup || TriggerKind.drop => (
    fits: <String, Object?>{'material': 'minecraft:diamond'},
    misses: <String, Object?>{'material': 'minecraft:emerald'},
  ),
  TriggerKind.regionEnter || TriggerKind.regionLeave => (
    fits: <String, Object?>{'region': 'spawn'},
    misses: <String, Object?>{'region': 'arena'},
  ),
  TriggerKind.menuOpen || TriggerKind.menuClose => (
    fits: <String, Object?>{'menu': 'list'},
    misses: <String, Object?>{'menu': 'other'},
  ),
  TriggerKind.menuClick => (
    fits: <String, Object?>{'menu': 'list', 'component': 'details'},
    misses: <String, Object?>{'menu': 'other', 'component': 'other'},
  ),
  TriggerKind.inventoryClick => (
    fits: <String, Object?>{'menu': 'chest', 'component': '$_slot'},
    misses: <String, Object?>{'menu': 'other', 'component': 'other'},
  ),
  TriggerKind.interval => (
    fits: <String, Object?>{'everyTicks': 20, 'scope': 'player'},
    misses: <String, Object?>{'everyTicks': 200},
  ),
  _ => (fits: const <String, Object?>{}, misses: const <String, Object?>{}),
};

/// What the chat of the player says after the trigger happened.
Future<List<String>> _chatAfter(
  TriggerKind trigger,
  Json options, {
  Json document = const <String, Object?>{},
  List<Object?> actions = _says,
}) async {
  final List<ExampleDocument> documents = <ExampleDocument>[
    _menu,
    _chest,
    _other('first', 'command', 'first'),
    _other('place', 'region_enter', 'spawn'),
    _entry(trigger, options, document: document, actions: actions),
  ];
  if (trigger == TriggerKind.menuClick ||
      trigger == TriggerKind.inventoryClick) {
    return _press(trigger, documents);
  }
  final Played played = Played(documents, filters: const LanguageFilters());
  try {
    if (_deed(trigger) case final void Function(Played) deed) {
      deed(played);
    } else {
      played.run.run(played.named('behavior', 'tells'));
    }
    return played.chat;
  } finally {
    played.end();
  }
}

/// What is pressed has to be drawn first.
Future<List<String>> _press(
  TriggerKind trigger,
  List<ExampleDocument> documents,
) async {
  final PlayedWorld played = await PlayedWorld.open(documents);
  final bool isMenu = trigger == TriggerKind.menuClick;
  played.run.say(isMenu ? '/list' : '/chest');
  await played.step(2);
  if (isMenu) {
    played.run.menus.own.pressPart('details');
  } else {
    final HudSpot slot = played.sheet.spots.lastWhere(
      (HudSpot it) => it.id == _slot,
    );
    played.play.hand.onScreen(
      HudPress(slot.x + 1, slot.y + 1, played.sheet, spot: slot),
    );
  }
  try {
    return played.chat;
  } finally {
    played.end();
  }
}

/// A behavior that makes the event `opened` of the command `/first`, and names
/// the region `spawn`.
ExampleDocument _other(String id, String trigger, String name) => (
  'behavior',
  id,
  jsonEncode(<String, Object?>{
    'schemaVersion': 2,
    'revision': 1,
    'enabled': true,
    'on': <Object?>[
      <String, Object?>{
        'trigger': trigger,
        trigger == 'command' ? 'name' : 'region': name,
        'do': <Object?>[
          <String, Object?>{'type': 'emit', 'name': 'opened'},
        ],
      },
    ],
  }),
);

void main() {
  test('the editor knows the triggers of the plugin and no other', () {
    final Set<String> known = <String>{
      for (final TriggerKind each in TriggerKind.values) each.key,
    };
    final PluginFields fields = PluginFields('gloss-behaviors.schema.json');
    expect(fields.byPath['.on[].trigger']!.values!.toSet(), known);
    final Object? results = jsonDecode(
      File(
        glossRepositoryFilePath(
          'src/test/resources/preview_vectors/behavior-accepts.json',
        ),
      ).readAsStringSync(),
    );
    expect(
      <Object?>{
        for (final Object? each in results! as List<Object?>)
          (each! as Json)['trigger'],
      }.difference(known),
      isEmpty,
    );
  });

  for (final TriggerKind trigger in TriggerKind.values) {
    group(trigger.key, () {
      final ({Json fits, Json misses}) options = _options(trigger);
      test('starts a behavior', () async {
        expect(await _chatAfter(trigger, options.fits), contains(_said));
      });
      if (_deed(trigger) == null) return;

      test('is held back by each of its options', () async {
        expect(
          options.misses.keys.toSet().union(<String>{
            if (trigger == TriggerKind.interval) 'scope',
          }),
          trigger.options,
        );
        for (final MapEntry<String, Object?> each in options.misses.entries) {
          expect(
            await _chatAfter(trigger, <String, Object?>{
              ...options.fits,
              each.key: each.value,
            }),
            isNot(contains(_said)),
            reason: each.key,
          );
        }
      });

      test('asks for the condition and the permission', () async {
        for (final Json more in const <Json>[
          <String, Object?>{'when': 'false'},
          <String, Object?>{'permission': 'nobody.has.this'},
        ]) {
          expect(
            await _chatAfter(trigger, <String, Object?>{
              ...options.fits,
              ...more,
            }),
            isNot(contains(_said)),
            reason: '$more',
          );
        }
      });
    });
  }

  group('a behavior', () {
    Future<List<String>> chat(Json document, [List<Object?> actions = _says]) =>
        _chatAfter(
          TriggerKind.command,
          const <String, Object?>{'name': 'cover'},
          document: document,
          actions: actions,
        );

    test('that is off does nothing', () async {
      expect(
        await chat(const <String, Object?>{'enabled': false}),
        isNot(contains(_said)),
      );
    });

    test('keeps the kind of each value', () async {
      Future<String> told(String type, Object initial) async => (await chat(
        <String, Object?>{
          'state': <String, Object?>{
            'count': <String, Object?>{
              'type': type,
              'scope': 'player',
              'default': initial,
            },
          },
        },
        const <Object?>[
          <String, Object?>{
            'type': 'message',
            'message': 'now {{ state.count }}',
          },
        ],
      )).last;
      expect(await told('number', 3), 'now 3');
      expect(await told('string', 'three'), 'now three');
      expect(await told('boolean', true), 'now true');
    });
  });
}
