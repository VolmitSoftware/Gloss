/// What the list of Play says of each action.
library;

import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/preview/action_log.dart';
import 'package:test/test.dart';

LoggedAction _of(Map<String, Object?> action, [Map<String, Object>? values]) =>
    loggedActionFrom(
      HuiAction.fromJson(action),
      values: values ?? const <String, Object>{},
    );

void main() {
  test('a command runs as the player unless it names the server', () {
    for (final (String? source, bool asPlayer, bool known)
        in const <(String?, bool, bool)>[
          ('player', true, true),
          ('PLAYER', true, true),
          ('server', false, true),
          ('GLOBAL', false, true),
          ('Player', true, false),
          ('nonsense', true, false),
          ('', true, false),
          (null, true, false),
        ]) {
      final LoggedCommand command = LoggedCommand(
        command: 'heal',
        source: source,
      );
      expect(command.asPlayer, asPlayer, reason: '$source');
      expect(command.asConsole, !asPlayer, reason: '$source');
      expect(command.sourceRecognized, known, reason: '$source');
      expect(command.rawSource, source ?? '');
    }
  });

  test('one leading slash goes', () {
    for (final (String written, String runs) in const <(String, String)>[
      ('heal', 'heal'),
      ('/heal', 'heal'),
      ('  /heal  ', 'heal'),
      ('//heal', '/heal'),
    ]) {
      final LoggedAction logged = _of(<String, Object?>{
        'type': 'command',
        'command': written,
      });
      expect((logged as LoggedCommand).command, runs);
    }
  });

  test('a sound says when nobody can hear it', () {
    final LoggedSound silent = _of(const <String, Object?>{
      'type': 'sound',
      'sound': 'block.note_block.bell',
      'source': 'block',
      'volume': 0,
      'pitch': 2,
    }) as LoggedSound;
    expect(silent.key, 'block.note_block.bell');
    expect((silent.category, silent.volume, silent.pitch), ('block', 0, 2));
    expect(silent.inaudible, isTrue);
    expect(silent.categoryMissing, isFalse);
  });

  test('what the server passes over says what it is', () {
    for (final Map<String, Object?> action in const <Map<String, Object?>>[
      <String, Object?>{'type': 'command', 'command': ' / '},
      <String, Object?>{'type': 'message', 'message': ' '},
      <String, Object?>{'type': 'teleport', 'world': 'world', 'y': 64},
      <String, Object?>{'type': 'connect', 'server': 'bad server'},
      <String, Object?>{'type': 'title', 'subtitle': 'alone'},
      <String, Object?>{'type': 'give'},
      <String, Object?>{'type': 'surface'},
    ]) {
      final LoggedAction logged = _of(action);
      expect(logged, isA<LoggedNothing>(), reason: '$action');
      expect((logged as LoggedNothing).type, action['type']);
    }
  });

  test('a place, a server and a menu', () {
    final LoggedTeleport place = _of(const <String, Object?>{
      'type': 'teleport',
      'world': 'minecraft:overworld',
      'x': 1,
      'y': 64,
      'z': -2,
      'yaw': 90,
      'pitch': 0,
    }) as LoggedTeleport;
    expect((place.action.x, place.action.y, place.action.z), (1, 64, -2));
    expect(
      (_of(const <String, Object?>{
        'type': 'connect',
        'server': 'lobby-1',
      }) as LoggedConnect).server,
      'lobby-1',
    );
    final LoggedNavigation next = _of(const <String, Object?>{
      'type': 'navigate',
      'mode': 'push',
      'target': 'shops/confirm',
    }) as LoggedNavigation;
    expect((next.mode, next.target), ('push', 'shops/confirm'));
  });

  test('a variable is there with what it has now', () {
    const Map<String, Object> values = <String, Object>{
      'session.tab': 'food',
      'state.coins': 12.0,
    };
    LoggedValue value(Map<String, Object?> action) =>
        _of(action, values) as LoggedValue;
    final LoggedValue tab = value(const <String, Object?>{
      'type': 'setSession',
      'var': 'tab',
      'value': "'food'",
    });
    expect((tab.name, tab.value), ('session.tab', 'food'));
    final LoggedValue coins = value(const <String, Object?>{
      'type': 'addState',
      'key': 'coins',
      'value': '2',
    });
    expect((coins.name, coins.value), ('state.coins', 12.0));
    final LoggedValue gone = value(const <String, Object?>{
      'type': 'clearState',
      'key': 'seen',
    });
    expect((gone.name, gone.value), ('state.seen', null));
  });

  test('every other action shows what tells it from the next', () {
    for (final (Map<String, Object?> action, String detail)
        in const <(Map<String, Object?>, String)>[
          (
            <String, Object?>{
              'type': 'title',
              'title': 'Hello',
              'subtitle': 'you',
            },
            'Hello',
          ),
          (
            <String, Object?>{
              'type': 'give',
              'item': <String, Object?>{'item': 'minecraft:apple'},
              'amount': 3,
            },
            'minecraft:apple',
          ),
          (<String, Object?>{'type': 'surface', 'surface': 'goals'}, 'goals'),
          (<String, Object?>{'type': 'economy', 'amount': 25}, '25'),
          (<String, Object?>{'type': 'close'}, ''),
        ]) {
      final LoggedRuntimeAction logged = _of(action) as LoggedRuntimeAction;
      expect((logged.type, logged.detail), (action['type'], detail));
    }
  });
}
