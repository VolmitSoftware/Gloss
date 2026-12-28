/// What the chat says when somebody comes and goes: three messages that are in
/// the file or not, and other words for some players.
library;

import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _message(
  String text, [
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'enabled': true,
  'audience': 'network',
  'presentation': <String, Object?>{'text': text},
  'variants': <Object?>[],
  ...more,
};

Future<ScreenDriver> _open(
  Map<String, Object?> messages, {
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
}) => openHud(
  WorkspaceDocKind.connections,
  <String, Object?>{'schemaVersion': 1, 'revision': 1, ...messages},
  width: width,
  mode: mode,
);

const PartRef _join = PartRef('messages', 'join');
const PartRef _leave = PartRef('messages', 'leave');
const PartRef _firstJoin = PartRef('messages', 'firstJoin');

void main() {
  for (final double width in <double>[1440, 390]) {
    test('the messages stand in the chat at $width', () async {
      final ScreenDriver screen = await _open(<String, Object?>{
        'join': _message('&a+ &f{{ subject.name }} &7joined'),
        'leave': _message('&c- &f{{ subject.name }} &7left'),
      }, width: width);
      await screen.showDesign();
      expect(screen.chat, '+ Magic_Psycho joined\n- SwiftSwamp left');
      screen.expectNothingWrong();
      await screen.pressStage('Morgan');
      expect(screen.chat, '- Morgan left');
      await screen.pressStage('SwiftSwamp');
      expect(screen.chat, '- Morgan left\n+ SwiftSwamp joined');
      // The first time counts as any other while it has no words of its own.
      await screen.press('New player');
      expect(screen.chat, endsWith('\n+ Cyberpwn joined'));
      expect(screen.onScreen.tab!.spoken, contains('Cyberpwn'));
    });
  }

  test('a message is added, says something, and goes again', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'leave': _message('Bye'),
    });
    expect(
      <String>[
        for (final OpenPart part in screen.parts('messages')) part.line.name,
      ],
      <String>['Join, not sent', 'Leave', 'First join, not sent'],
    );
    await screen.openPart(_join);
    expect(screen.control('Enabled'), isNull);
    await screen.press('Add the block');
    expect(screen.file('join.enabled'), isTrue);
    expect(screen.chat, '+ Magic_Psycho joined\nBye');
    await screen.edit('Text', '&bWelcome {{ subject.name }}');
    expect(screen.chat, contains('Welcome Magic_Psycho'));
    // The game keeps its own line where Gloss is silent.
    await screen.press('Enabled');
    expect(screen.chat, 'Magic_Psycho joined the game\nBye');
    expect(screen.parts('messages').first.line.muted, isTrue);

    await screen.press('What to do with Join');
    await screen.press('Delete');
    expect(screen.file('join'), isNull);
    expect(screen.control('Add the block'), isNotNull);
    await screen.press('Undo delete message');
    expect(
      screen.file('join.presentation.text'),
      '&bWelcome {{ subject.name }}',
    );
  });

  test('the page of the document leads to every message', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'join': _message('Hello', <String, Object?>{
        'variants': <Object?>[
          <String, Object?>{
            'when': 'viewer.op',
            'presentation': <String, Object?>{'text': 'Staff'},
          },
        ],
      }),
    }, mode: EditorMode.simple);
    await screen.press('First join, not sent');
    expect(screen.session.ui.part, _firstJoin);
    await screen.openPart(PartRef.document);
    await screen.press('viewer.op');
    expect(screen.session.ui.part.within, _join);
  });

  test('all three can be there', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'join': _message('Hello'),
    });
    for (final PartRef message in <PartRef>[_leave, _firstJoin]) {
      await screen.openPart(message);
      await screen.press('Add the block');
    }
    expect(screen.file('leave.presentation.text'), contains('left'));
    expect(screen.file('firstJoin.presentation.text'), contains('joined'));
    expect(screen.chat, 'Hello\n+ Morgan joined\n- SwiftSwamp left');
  });

  group('looks', () {
    test('start with the words of the message and with staff', () async {
      final ScreenDriver screen = await _open(<String, Object?>{
        'join': _message('Hello {{ subject.name }}'),
      });
      await screen.add('looks', within: _join);
      expect(screen.file('join.variants'), <Object?>[
        <String, Object?>{
          'priority': 10,
          'when': "inGroup('subject', 'staff')",
          'presentation': <String, Object?>{'text': 'Hello {{ subject.name }}'},
        },
      ]);
      expect(
        screen.session.ui.part,
        const PartRef('looks', '0', within: _join),
      );
      await screen.edit('Text', 'Staff {{ subject.name }}');
      expect(screen.chat, startsWith('Staff Magic_Psycho\n'));
      screen.expectText("Join: inGroup('subject', 'staff')");
      await screen.openPart(_join);
      expect(screen.chat, startsWith('Hello Magic_Psycho\n'));
    });

    test('the highest one whose condition holds is sent', () async {
      Map<String, Object?> look(int priority, String when, String text) =>
          <String, Object?>{
            'priority': priority,
            'when': when,
            'presentation': <String, Object?>{'text': text},
          };
      final ScreenDriver screen = await _open(<String, Object?>{
        'join': _message('Hello', <String, Object?>{
          'variants': <Object?>[
            look(1, "inGroup('subject', 'staff')", 'Low'),
            look(5, "inGroup('subject', 'staff')", 'High'),
          ],
        }),
      });
      expect(screen.chat, startsWith('Hello\n'));
      screen.page.run(
        () => screen.session.sample.groups = const <String>{'staff'},
      );
      await screen.settle();
      expect(screen.chat, startsWith('High\n'));
      screen.expectText("Join: inGroup('subject', 'staff'), by its condition");
    });

    test('bring a message that was not in the file', () async {
      final ScreenDriver screen = await _open(<String, Object?>{
        'join': _message('Hello'),
      });
      await screen.add('looks', within: _leave);
      expect(screen.file('leave.enabled'), isTrue);
      expect(screen.file('leave.variants'), hasLength(1));
    });
  });

  test(
    'an empty text sends nothing, and a hidden message is the game\'s',
    () async {
      final ScreenDriver screen = await _open(<String, Object?>{
        'join': _message(''),
        'leave': _message('Bye', <String, Object?>{'show': 'false'}),
      });
      expect(screen.chat, 'SwiftSwamp left the game');
      final ScreenDriver hidden = await _open(<String, Object?>{
        'join': _message('Hello'),
        'show': false,
      });
      hidden.expectText('The show condition is false for this sample.');
    },
  );

  test('a line fades after ten seconds', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'join': _message('Hello {{ subject.name }}'),
      'leave': _message('Bye {{ subject.name }}'),
    });
    final int start = screen.session.playback.ms + 1000;
    await screen.at(start);
    await screen.pressStage('Alex');
    expect(screen.onScreen.chat!.lines.single.age, 0);
    await screen.at(start + 9500);
    expect(screen.onScreen.chat!.lines.single.age, 190);
    await screen.at(start + 10000);
    expect(screen.chat, 'Hello Magic_Psycho\nBye SwiftSwamp');
  });

  test('conditions of the document and of a message are Advanced', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'join': _message('Hello'),
    }, mode: EditorMode.simple);
    expect(screen.group('Visibility'), isNull);
    await screen.openPart(_join);
    expect(screen.group('Visibility'), isNull);
    screen.page.run(() => screen.session.setMode(EditorMode.advanced));
    await screen.settle();
    expect(screen.group('Visibility'), isNotNull);
    await screen.openPart(PartRef.document);
    expect(screen.group('Visibility'), isNotNull);
  });
}
