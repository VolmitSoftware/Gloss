/// Every action of the plugin, and every field of it, changes what a player
/// sees in the World or what the list of actions in Play says of it, or
/// `not_shown.dart` says why not.
library;

import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show BoxKey;
import 'package:block_stage/block_stage.dart' show WalkInput;
import 'package:gloss_editor/doctype/unread_reason.dart';
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/model/hui_actions.dart';
import 'package:gloss_editor/model/model.dart' show HuiMenu;
import 'package:gloss_editor/preview/action_log.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_painter.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart' show HudPress;
import 'package:gloss_editor/stage/hud/parts/anvil.dart';
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_run.dart';
import 'package:mcp_link/mcp_link.dart' show Json;
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/recording_brush.dart';
import '../world_page/played_world.dart';
import 'documents/actions.dart';
import 'not_shown.dart';
import 'other_values.dart';
import 'plugin_fields.dart';
import 'stage_print.dart';

final PluginFields _fields = PluginFields(
  'gloss.schema.json',
  root: r'#/$defs/action',
);

List<Json> _says(String words) => <Json>[
  <String, Object?>{'type': 'message', 'message': words},
];

Json _part(String id, double x, Json data) => <String, Object?>{
  'id': id,
  'offset': <double>[x, 0, 0],
  'data': data,
};

Json _words(String text) => <String, Object?>{
  'type': 'decoration',
  'icon': <String, Object?>{'type': 'text', 'text': text},
};

/// The menu whose button does [actions]. Its words tell what they changed.
Json _start(List<Json> actions) => <String, Object?>{
  'offset': <double>[0, 0, 3],
  'actions': <String, Object?>{
    for (final String each in const <String>['named', 'stone', 'd', 'less'])
      each: _says('Called $each'),
  },
  'components': <Object?>[
    _part('go', 0, <String, Object?>{
      'type': 'button',
      'icon': <String, Object?>{'type': 'item', 'item': 'minecraft:diamond'},
      'actions': actions,
    }),
    _part('word', 1, _words('{{ session.word }}')),
    _part('rows', -1, <String, Object?>{
      'type': 'list',
      'var': 'entry',
      'source': "['one', 'two', 'three', 'four']",
      'pageSize': 1,
      'template': _words('{{ entry }}'),
    }),
  ],
};

ExampleDocument _document(String kind, String name, Json file) =>
    (kind, name, jsonEncode(file));

Json _versioned(int version, Json file) => <String, Object?>{
  'schemaVersion': version,
  'revision': 1,
  ...file,
};

/// What the actions point at, each once more under a name that
/// `other_values.dart` tries.
final List<ExampleDocument> _others = <ExampleDocument>[
  for (final String name in const <String>[
    'cover-looks',
    'less',
  ]) ...<ExampleDocument>[
    _document('menu', name, <String, Object?>{
      'offset': <double>[0, 0, 3],
      'components': <Object?>[_part('it', 0, _words('Menu $name'))],
    }),
    _document(
      'inventory',
      name,
      _versioned(1, <String, Object?>{
        'title': 'Chest $name {{ args.page }}',
        'resolution': '9x1',
      }),
    ),
  ],
  for (final String name in const <String>['cover-line', 'less'])
    _document(
      'surface',
      name,
      _versioned(1, <String, Object?>{
        'surface': 'actionbar',
        // Shows only when it is sent.
        'select': <String, Object?>{'when': 'false'},
        'presentation': <String, Object?>{'text': 'Surface $name'},
      }),
    ),
  _document(
    'behavior',
    'keeps',
    _versioned(2, <String, Object?>{
      'enabled': true,
      'state': <String, Object?>{
        'coins': _state('number', 0),
        'less': _state('number', 0),
        'seen.intro': _state('boolean', false),
        'd': _state('boolean', true),
      },
      'on': <Object?>[
        for (final String name in const <String>['opened', 'less'])
          <String, Object?>{
            'trigger': 'emit',
            'name': name,
            'do': _says('Heard $name {{ args.door }}'),
          },
      ],
    }),
  ),
];

Json _state(String type, Object value) => <String, Object?>{
  'type': type,
  'scope': 'player',
  'default': value,
};

/// Why the plugin refuses a button with [action].
List<String> _issues(Json action) => <String>[
  for (final HuiIssue each in validateHuiMenu(
    HuiMenu.fromJson(_start(<Json>[action])),
  ))
    if (each.severity == HuiSeverity.error) '${each.path} ${each.message}',
];

/// What a player sees from the press on, and what Play says that ran.
Future<String> _played(List<Json> before, Json action) async {
  final StringBuffer out = StringBuffer();
  final PlayedWorld it = await PlayedWorld.open(<ExampleDocument>[
    _document(
      'menu',
      'start',
      _start(<Json>[
        ...before,
        action,
        for (final String name in const <String>[
          'state.coins',
          'state.less',
          'state.seen.intro',
          'session.word',
          'session.stone',
        ])
          ..._says('$name is {{ $name }}'),
      ]),
    ),
    ..._others,
  ], pictures: MemoryPictures(hasAll: true));
  expect(<String>[
    for (final DocumentReading each in it.run.documents.all)
      if (each.unread case final UnreadReason why)
        '${each.runtimeId}: ${why.message}',
  ], isEmpty);
  it.run.say('/start');
  await it.step(2);
  final double from = it.run.now;
  final HudPainter painter = await _painter;
  // He presses three times: he answers what comes up, leaves it, and lets it
  // stand until the time is over.
  final bool asks = const <String>{'prompt', 'dialog'}.contains(action['type']);
  for (final int tick in <int>[
    ...const <int>[1, 5, 6, 12, 20, 25, 45, 70],
    if (asks) 110,
  ]) {
    if (tick == 1 || tick == 20 || asks && tick == 45) {
      it.play.hand.pressKey('menu/go');
    }
    if (tick == 12) await _answer(it, out);
    if (asks && tick == 25) it.key(BoxKey.escape);
    it.run.walk.input = WalkInput(sneak: tick == 6);
    await it.step(tick - (it.run.now - from).round());
    // A frame of the page.
    it.run.clock.refit();
    await it.look();
    out.writeln('tick $tick');
    it.chat.forEach(out.writeln);
    final RecordingBrush brush = RecordingBrush(width: 960, height: 640);
    painter.paintMarks(brush, it.sheet.marks, it.sheet.font, it.gui);
    brush.calls.forEach(out.writeln);
    framePrint(it.play.world.seen!, out);
    out
      ..writeln(it.run.heard?.sound)
      ..writeln(it.run.effects.saidAt(it.run.now))
      // He only sees himself from outside.
      ..writeln(it.run.effects.glowOf('player', it.run.now))
      ..writeln(it.run.menus.own.id);
  }
  out.writeln(_logged(loggedActionFrom(HuiAction.fromJson(action))));
  it.end();
  return '$out';
}

final Future<HudPainter> _painter = () async {
  final HudPack pack = HudPack.of(
    MemoryHost(pictures: MemoryPictures(hasAll: true)),
  );
  await pack.readAll();
  return HudPainter(pack);
}();

/// Points at every button, then takes the result of the anvil or presses the
/// first one.
Future<void> _answer(PlayedWorld it, StringBuffer out) async {
  final Iterable<HudSpot> buttons = it.sheet.spots.where(
    (HudSpot spot) =>
        const <String>{'Yes', 'Leave'}.contains(spot.label) ||
        spot.id == HudAnvil.taken,
  );
  for (final HudSpot button in buttons) {
    final HudSheet sheet = it.play.hud.now.lay(
      HudSheet(
        it.sheet.font,
        it.sheet.width,
        it.sheet.height,
        pointer: (x: button.x + 1, y: button.y + 1),
      ),
    );
    for (final HudMark mark in sheet.marks) {
      if (mark is HudWords) out.writeln(mark.line.plain);
    }
  }
  if (!it.run.screens.isOpen || buttons.isEmpty) return;
  final HudSpot button = buttons.first;
  it.run.screens.press(
    HudPress(button.x + 1, button.y + 1, it.sheet, spot: button),
  );
}

/// All that Play has to say about it.
Object _logged(LoggedAction action) => switch (action) {
  LoggedCommand() => (action.command, action.rawSource),
  LoggedSound() => (action.key, action.category, action.volume, action.pitch),
  LoggedMessage() => action.message,
  LoggedTeleport(action: final HuiTeleportAction place) => '${place.toJson()}',
  LoggedConnect() => action.server,
  LoggedNavigation() => (action.mode, action.target),
  LoggedRuntimeAction() => (action.type, action.detail),
  LoggedValue() => action.name,
  LoggedNothing() => action.type,
};

void main() {
  test('every action of the plugin is tried here', () {
    final PluginField type = _fields.byPath['.type']!;
    expect(<Object?>{
      for (final TriedAction each in actions) each.$2['type'],
    }, type.values!.toSet());
  });

  test(
    'any action can wait for its click, its condition and its time',
    () async {
      expect(
        await _unseen(<TriedAction>[
          actions.first,
        ], (String path) => path[0] == '.'),
        isEmpty,
      );
    },
  );

  final Map<String, List<TriedAction>> byType = <String, List<TriedAction>>{};
  for (final TriedAction each in actions) {
    (byType['${each.$2['type']}'] ??= <TriedAction>[]).add(each);
  }
  for (final MapEntry<String, List<TriedAction>> each in byType.entries) {
    test('${each.key} shows every field', () async {
      expect(
        await _unseen(
          each.value,
          (String path) => path.startsWith('<${each.key}>'),
        ),
        isEmpty,
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}

/// The fields for [isAsked] that change nothing in any of [tries].
Future<Set<String>> _unseen(
  List<TriedAction> tries,
  bool Function(String path) isAsked,
) async {
  final Set<String> open = <String>{
    for (final String path in _fields.byPath.keys)
      if (isAsked(path) && path != '.type' && whyNoAction(path) == null) path,
  };
  for (final (List<Json> before, Json action) in tries) {
    expect(_issues(action), isEmpty);
    final String usual = await _played(before, action);
    expect(await _played(before, action), usual, reason: 'It rolls something.');
    for (final FieldPlace place in _fields.placesIn(action)) {
      if (!open.contains(place.field.path)) continue;
      for (final Object? value in otherValues(place, _read(action, place))) {
        final Json next = jsonDecode(jsonEncode(action)) as Json;
        _put(next, place.way, value);
        if (_issues(next).isNotEmpty || await _played(before, next) == usual) {
          continue;
        }
        open.remove(place.field.path);
        break;
      }
    }
  }
  return open;
}

Object? _read(Object? node, FieldPlace place) {
  for (final Object step in place.way) {
    node = switch ((node, step)) {
      (final Json map, final String key) => map[key],
      (final List<Object?> list, final int index) => list[index],
      _ => null,
    };
  }
  return node;
}

void _put(Json action, List<Object> way, Object? value) {
  Object? node = action;
  for (final Object step in way.take(way.length - 1)) {
    node = switch ((node, step)) {
      (final Json map, final String key) => map[key] ??= <String, Object?>{},
      (final List<Object?> list, final int index) => list[index],
      _ => null,
    };
  }
  switch ((node, way.last)) {
    case (final Json map, final String key):
      map[key] = value;
    case (final List<Object?> list, final int index):
      list[index] = value;
  }
}
