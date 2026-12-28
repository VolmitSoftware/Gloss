/// The chat channel: lines that go through it, and looks that hold only what
/// differs from the channel.
library;

import 'package:gloss_editor/host/chat_filters.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/language_filters.dart';
import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _channel([
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'schemaVersion': 2,
  'revision': 1,
  'show': true,
  'channel': <String, Object?>{
    'name': 'global',
    'default': true,
    'scope': 'global',
    'permission': '',
    'radius': 0,
    'priority': 0,
    'cooldownTicks': 0,
    'aliases': <Object?>[],
  },
  'format': '&7{{ sender.name }} says {{ message }}',
  'card': <Object?>[],
  'mentions': <String, Object?>{
    'enabled': true,
    'pattern': '@{name}',
    'render': '<gold>@{{ mention.name }}</gold>',
    'messageFormat': 'Ping! {{ message }}',
    'sound': 'minecraft:block.note_block.bell',
    'permission': 'gloss.chat.mention',
  },
  ...more,
};

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
  ChatFilters filters = const NoChatFilters(),
}) => openHud(
  WorkspaceDocKind.channel,
  document,
  width: width,
  mode: mode,
  filters: filters,
);

void main() {
  for (final double width in <double>[1440, 390]) {
    test('three messages stand in the format at $width', () async {
      final ScreenDriver screen = await _open(_channel(), width: width);
      await screen.showDesign();
      expect(screen.chat.split('\n'), <String>[
        'Alex says The garden is open',
        'Ping! @Steve come and see the new build',
        'Alex says I found [Diamond Sword], more on example.com',
      ]);
      screen.expectNothingWrong();
      await screen.press('Morgan');
      expect(
        screen.chat,
        contains('Alex says @Steve come and see the new build'),
      );
    });
  }

  group('a line', () {
    test('goes through the channel', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'items': <String, Object?>{'render': '<aqua>{{ item.name }}</aqua>'},
          'links': <String, Object?>{'render': '[{{ link.host }}]'},
        }),
      );
      await screen.say('Look at [item] on https://example.net/shop');
      expect(
        screen.chat.split('\n').last,
        'Alex says Look at Diamond Sword on [example.net]',
      );
      expect(screen.onScreen.chat!.typed!.text, '');
      await screen.press('Sample');
      await screen.press('Sender can mention players');
      expect(screen.chat, isNot(contains('Ping!')));
      await screen.key('Escape');
      await screen.pressGroup('Web links');
      await screen.pressGroup('Item links');
      await screen.edit('Item token', '<i>');
      expect(screen.file('items.token'), '<i>');
    });

    test('plays the sound for the one it names', () async {
      final ScreenDriver screen = await _open(_channel());
      await screen.say('hey @steve');
      screen.expectText('Sound minecraft:block.note_block.bell');
      await screen.press('Morgan');
      expect(
        screen.page.outline,
        isNot(contains('Sound minecraft:block.note_block.bell')),
      );
    });

    test('that comes too fast or twice stays away', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'throttle': <String, Object?>{'minIntervalTicks': 0},
        }),
      );
      await screen.say('Hello there');
      await screen.say(' hello  There ');
      screen.expectText('Said twice');
      expect(screen.chat.split('\n').last, 'Alex says Hello there');
      // The server answers the one who wrote it.
      await screen.press('Alex');
      expect(screen.chat.split('\n').last, '[Gloss]: You already said that.');
      await screen.pressGroup('Message limits');
      await screen.edit('Minimum interval', '200');
      await screen.say('Something else');
      screen.expectText('Too fast');
    });

    test('goes through the filters of the server', () async {
      final ScreenDriver screen = await _open(
        _channel(),
        filters: const LanguageFilters(),
      );
      await screen.pressGroup('Message filters');
      await screen.press('Add filter');
      expect(screen.file('filters'), <Object?>[
        <String, Object?>{'match': 'pattern', 'replace': ''},
      ]);
      await screen.edit('RE2 pattern', 'new build');
      await screen.edit('Literal replacement', 'garden');
      expect(screen.chat, contains('Ping! @Steve come and see the garden'));
      await screen.edit('RE2 pattern', '.*(open|more).*');
      await screen.edit('Literal replacement', '');
      screen.expectText('Filter drops it');
      expect(screen.chat, 'Ping! @Steve come and see the new build');
    });

    test('says when the engine for the filters is not there', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'filters': <Object?>[
            <String, Object?>{'match': 'a', 'replace': 'b'},
          ],
        }),
      );
      screen.expectText('RE2 filtering preview requires a browser.');
    });

    test('is not there while the show condition is false', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{'show': 'false'}),
      );
      screen.expectText('The show condition is false for this sample.');
    });

    test('moves with the clock', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{'format': 'at {{ time.ms }} {{ message }}'}),
      );
      expect(screen.enabled('Pause'), isTrue);
      await screen.at(4000);
      expect(screen.chat, contains('at 4000'));
    });
  });

  group('the chat', () {
    test('closes, fades and opens with a change', () async {
      final ScreenDriver screen = await _open(_channel());
      final int start = screen.session.playback.ms + 1000;
      await screen.at(start);
      await screen.say('Bye');
      await screen.at(start + 1000);
      await screen.key('Escape');
      expect(screen.onScreen.chat!.open, isFalse);
      expect(screen.chat, contains('Bye'));
      final double age = screen.onScreen.chat!.lines.last.age;
      expect(age, 20);
      await screen.at(start + 11000);
      expect(screen.chat, isEmpty);
      await screen.edit('Normal message format', '{{ message }}!');
      expect(screen.onScreen.chat!.open, isTrue);
      expect(screen.chat, contains('Bye!'));
    });

    test('keeps ten lines', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'throttle': <String, Object?>{'minIntervalTicks': 0},
        }),
      );
      for (int line = 0; line < 12; line++) {
        await screen.say('line $line');
      }
      expect(screen.chat.split('\n'), hasLength(10));
      expect(screen.chat, isNot(contains('line 1\n')));
    });

    test('shows the card, the item and the address of a link', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'format':
              "<hover:show_text:'{{ card }}'>{{ sender.name }}</hover>: "
              '{{ message }}',
          'card': <Object?>['&bAlex', 'Rank: &aBuilder'],
        }),
      );
      List<String> tip(String part) {
        final HudSpot spot = screen.sheet.spots.lastWhere(
          (HudSpot spot) => spot.label == part,
        );
        return <String>[
          for (final HudLine line in screen.onScreen.chat!.tips[spot.id]!)
            line.plain,
        ];
      }

      expect(tip('Alex'), <String>['Alex', 'Rank: Builder']);
      expect(tip('example.com'), <String>['https://example.com/garden']);
      expect(tip('[Diamond Sword]').first, 'Diamond Sword');
      expect(tip('[Diamond Sword]'), contains('When in Main Hand:'));
    });
  });

  group('looks', () {
    const PartRef look = PartRef('looks', 'variant');

    test('hold only what differs from the channel', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'mentions': <String, Object?>{'enabled': false},
        }),
      );
      await screen.add('looks');
      expect(screen.file('variants'), <Object?>[
        <String, Object?>{
          'id': 'variant',
          'priority': 0,
          'when': "inGroup('viewer', 'vip')",
        },
      ]);
      await screen.openPart(look);
      expect(screen.control('Normal message format'), isNull);
      expect(screen.chat, contains('Alex says @Steve come'));
      await screen.press('Same as the channel, Format');
      expect(
        screen.file('variants[0].format'),
        '&7{{ sender.name }} says {{ message }}',
      );
      await screen.edit('Normal message format', '&6[VIP] {{ message }}');
      expect(screen.chat, contains('[VIP] @Steve come'));
      screen.expectText('variant');
      await screen.press('Same as the channel, Format');
      expect(screen.file('variants[0].format'), isNull);
      expect(screen.chat, contains('Alex says @Steve come'));
    });

    test('take over what the server does without a value', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'variants': <Object?>[
            <String, Object?>{'id': 'variant', 'when': 'false'},
          ],
        }),
      );
      await screen.openPart(look);
      await screen.pressGroup('Message limits');
      await screen.press('Same as the channel, Message limits');
      expect(screen.control('Maximum repeats'), isNotNull);
      expect(screen.file('variants[0].throttle'), <String, Object?>{
        'minIntervalTicks': 10,
        'repeatWindowTicks': 100,
        'maxRepeats': 1,
      });
    });

    test('are drawn by their condition', () async {
      final ScreenDriver screen = await _open(
        _channel(<String, Object?>{
          'variants': <Object?>[
            <String, Object?>{
              'id': 'vip',
              'when': "inGroup('viewer', 'vip')",
              'format': 'VIP {{ message }}',
              'mentions': <String, Object?>{'enabled': false},
            },
          ],
        }),
      );
      expect(screen.chat, contains('Ping! @Steve come'));
      screen.expectText('Default');
      screen.page.run(
        () => screen.session.sample.groups = const <String>{'vip'},
      );
      await screen.settle();
      expect(screen.chat, contains('VIP @Steve come'));
      screen.expectText('vip, by its condition');
      await screen.openPart(defaultLook);
      expect(screen.chat, contains('Ping! @Steve come'));
      screen.expectText('Default');
    });
  });

  group('the channel', () {
    test('asks for what its audience needs', () async {
      final ScreenDriver screen = await _open(
        _channel(),
        mode: EditorMode.simple,
      );
      expect(screen.control('Radius in blocks'), isNull);
      expect(screen.control('Audience permission'), isNull);
      await screen.choose('Audience', 'radius');
      await screen.edit('Radius in blocks', '40');
      expect(screen.file('channel.scope'), 'radius');
      expect(screen.file('channel.radius'), 40);
      await screen.choose('Audience', 'permission');
      await screen.edit('Audience permission', 'chat.staff');
      await screen.edit('Aliases', 'g, all ,,');
      expect(screen.file('channel.aliases'), <Object?>['g', 'all']);
      expect(screen.file('channel.permission'), 'chat.staff');
    });

    test('an empty sound is silent and stays in the file', () async {
      final ScreenDriver screen = await _open(_channel());
      await screen.edit('Mention sound', '');
      expect(screen.file('mentions.sound'), '');
      await screen.say('hey @Steve');
      expect(screen.page.outline, isNot(contains('Sound ')));
    });

    test('shows its conditions and its filters only in Advanced', () async {
      final ScreenDriver screen = await _open(
        _channel(),
        mode: EditorMode.simple,
      );
      const List<String> advanced = <String>[
        'Visibility',
        'Message filters',
        'Filter policy',
      ];
      for (final String group in advanced) {
        expect(screen.group(group), isNull, reason: group);
      }
      screen.page.run(() => screen.session.setMode(EditorMode.advanced));
      await screen.settle();
      for (final String group in advanced) {
        expect(screen.group(group), isNotNull, reason: group);
      }
      await screen.pressGroup('Filter policy');
      await screen.edit('Maximum filters', '8');
      await screen.press('Keep completed');
      expect(screen.file('filtering.maxFilters'), 8);
      expect(screen.file('filtering.onLimit'), 'keep-completed');
    });
  });
}
