/// The answer in the server list: one ping that stands still, the request that
/// is simulated for it, and the links of the pause menu.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:gloss_editor/host/host_images.dart';
import 'package:gloss_editor/kinds/motd/motd_ping.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/services/image_library.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/parts/dialog.dart';
import 'package:gloss_editor/stage/hud/parts/pause_menu.dart';
import 'package:gloss_editor/stage/hud/parts/server_list.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:image/image.dart' as image;
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _entry(
  String line, [
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'lines': <Object?>[line],
  ...more,
};

Map<String, Object?> _motd(
  List<Object?> entries, [
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'entries': entries,
  'show': true,
  ...more,
};

List<String> _answer(ScreenDriver screen) =>
    screen.textsIn('Server list entry in game');

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
}) => openHud(
  WorkspaceDocKind.motd,
  document,
  width: width,
  mode: mode,
  images: const _Pictures(),
);

/// Reads PNG files with the size they have.
final class _Pictures implements HostImages {
  const _Pictures();

  @override
  Future<DecodedImageBatch?> decode(PageFile file) async {
    final Uint8List bytes = await file.read();
    final image.Image? picture = image.decodePng(bytes);
    if (picture == null) return null;
    return (
      name: file.name,
      frames: <DecodedImageFile>[
        (
          dataUri: 'data:image/png;base64,${base64Encode(bytes)}',
          width: picture.width,
          height: picture.height,
        ),
      ],
      totalFrames: 1,
    );
  }

  @override
  Future<DecodedPixels?> pixels(String dataUri) async => null;
}

PageFile _png(String name, int side) => PageFile.memory(
  name,
  image.encodePng(image.Image(width: side, height: side)),
);

/// Uploads [file] at the only icon field and waits for the answer.
Future<void> _upload(ScreenDriver screen, PageFile file) async {
  screen.page.desk.picks.add(<PageFile>[file]);
  await screen.press('Upload 64 x 64');
  await screen.until(
    () =>
        screen.session.open!.images.images.isNotEmpty ||
        screen.shows('a server icon must be exactly'),
  );
}

PartRef _entryAt(int index) => PartRef('entries', '$index');
PartRef _linkAt(int index) => PartRef('links', '$index');

/// The server's row, as the player's screen has it.
HudServerList _list(ScreenDriver screen) =>
    screen.onScreen.window! as HudServerList;

/// Lets the answer of a ping arrive.
Future<void> _arrives(ScreenDriver screen) =>
    screen.at(screen.session.playback.ms + 1000);

void main() {
  for (final double width in <double>[1440, 390]) {
    test('the row has the lines and the counts at $width', () async {
      final ScreenDriver screen = await _open(
        _motd(<Object?>[
          _entry('&aFirst', <String, Object?>{
            'lines': <Object?>['&aFirst', 'Second'],
            'online': '42',
            'max': '{{ server.maxPlayers }}',
          }),
        ]),
        width: width,
      );
      await screen.showDesign();
      final HudServer row = _list(screen).answer;
      expect(row.name.plain, 'My Server');
      expect(row.text.plain, 'First\nSecond');
      expect(row.count, '42/250');
      // The second line goes on in the colour of the first.
      expect(row.text.runs.last.color, 0x55FF55);
      expect(screen.hud('My Server'), isNotNull);
      screen.expectNothingWrong();
    });
  }

  test('a line without a colour is grey, and the ping has its bars', () async {
    final ScreenDriver screen = await _open(_motd(<Object?>[_entry('One')]));
    expect(_list(screen).answer.text.runs.single.color, 0x808080);
    List<String> sprites() => <String>[
      for (final HudMark mark in screen.sheet.marks)
        if (mark is HudImage) mark.sprite,
    ];
    expect(sprites(), contains('server_list/ping_5'));
    expect(sprites(), contains('unknown_server'));
    screen.page.run(() => screen.session.sample.ping = 700);
    await screen.settle();
    expect(sprites(), contains('server_list/ping_2'));
  });

  test('the players show under the pointer, with those who miss', () async {
    final ScreenDriver screen = await _open(
      _motd(<Object?>[
        _entry('One', <String, Object?>{
          'sample': <Object?>['&7Now playing', 'Sky'],
        }),
      ]),
    );
    final HudSheet sheet = screen.sheet;
    final HudSpot count = sheet.spots.singleWhere(
      (HudSpot spot) => spot.id == HudServerList.count,
    );
    List<String> words(HudSheet sheet) => <String>[
      for (final HudMark mark in sheet.marks)
        if (mark is HudWords) mark.line.plain,
    ];
    expect(words(sheet), isNot(contains('Sky')));
    final HudSheet over = screen.onScreen.lay(
      HudSheet(
        sheet.font,
        sheet.width,
        sheet.height,
        pointer: (x: count.x + 4, y: count.y + 4),
      ),
    );
    expect(words(over).reversed.take(3).toList().reversed, <String>[
      'Now playing',
      'Sky',
      '... and 84 more ...',
    ]);
    // A finger has no pointer to hold over it.
    await screen.pressStage('86/250, Hover sample');
    expect(words(screen.sheet), contains('Sky'));
    await screen.pressStage('86/250, Hover sample');
    expect(words(screen.sheet), isNot(contains('Sky')));
  });

  group('one ping', () {
    test('stands still until the row is pressed', () async {
      final ScreenDriver screen = await _open(
        _motd(<Object?>[_entry('at {{ time.ms }}')]),
      );
      String shown() => _list(screen).answer.text.plain;
      final String first = shown();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await screen.openPart(_linkAt(0));
      await screen.openPart(PartRef.document);
      expect(shown(), first);
      expect(screen.control('Refresh'), isNull);
      await screen.pressStage('My Server');
      expect(_list(screen).asks, isTrue);
      expect(shown(), isNot(first));
      await _arrives(screen);
      expect(_list(screen).asks, isFalse);
    });

    test('is asked for again by the entry that is opened', () async {
      final ScreenDriver screen = await _open(
        _motd(<Object?>[_entry('One'), _entry('Two')]),
      );
      final MotdPing ping = MotdPing.of(screen.session);
      expect(_answer(screen), contains('One'));
      expect(screen.textsIn('Stage'), contains('Entry 1'));
      final int number = ping.number;
      await screen.openPart(_entryAt(1));
      expect(ping.number, number + 1);
      expect(_answer(screen), contains('Two'));
      await screen.openPart(PartRef.document);
      expect(ping.number, number + 1);
      expect(_answer(screen), contains('Two'));
    });

    test('keeps the answer of the server while a condition is false', () async {
      final ScreenDriver screen = await _open(
        _motd(<Object?>[
          _entry('Hidden line', <String, Object?>{'show': 'false'}),
        ]),
      );
      final HudServer row = _list(screen).answer;
      expect(row.text.plain, 'A Minecraft Server');
      expect(row.count, '86/250');
      // Its own players stay in the list.
      expect(row.sample, hasLength(13));
    });

    test('says what is wrong with the entries', () async {
      final ScreenDriver screen = await _open(
        _motd(<Object?>[
          <String, Object?>{
            'lines': <Object?>['One.', 'Two.', 'Three.'],
          },
        ]),
      );
      screen.expectText('entry has 3 lines; Gloss rejects past 2');
      expect(screen.page.outline, contains('Two.'));
      expect(screen.page.outline, isNot(contains('"Three."')));
      final ScreenDriver none = await _open(_motd(<Object?>[]));
      none.expectText('No entries. Gloss would reject this file.');
    });
  });

  group('the links of the pause menu', () {
    final Map<String, Object?> document = _motd(
      <Object?>[_entry('One')],
      <String, Object?>{
        'links': <Object?>[
          <String, Object?>{'type': 'report_bug', 'url': 'https://a.example'},
          <String, Object?>{
            'label': '&bGarden map',
            'url': 'https://b.example',
          },
        ],
      },
    );
    List<HudButton> buttons(ScreenDriver screen) =>
        ((screen.onScreen.window! as HudDialog).body.single as HudGrid).buttons;

    test('are behind the arrow that joins the server', () async {
      final ScreenDriver screen = await _open(document);
      await screen.pressStage('Join Server');
      expect(screen.onScreen.window, isA<HudPauseMenu>());
      await screen.pressStage('Server Links...');
      expect(
        <String>[
          for (final HudButton button in buttons(screen)) button.label.plain,
        ],
        <String>['Report Server Bug', 'Garden map'],
      );
      expect(buttons(screen).last.label.runs.single.color, 0x55FFFF);
      await screen.pressStage('Back');
      await screen.pressStage('Disconnect');
      expect(screen.onScreen.window, isA<HudServerList>());
    });

    test('show while one of them is open', () async {
      final ScreenDriver screen = await _open(document);
      await screen.openPart(_linkAt(0));
      expect(buttons(screen), hasLength(2));
      await screen.pressStage('Garden map');
      expect(screen.session.ui.part, _linkAt(1));
      await screen.openPart(PartRef.document);
      expect(screen.onScreen.window, isA<HudServerList>());
    });

    test('a server without any has no button for them', () async {
      final ScreenDriver screen = await _open(_motd(<Object?>[_entry('One')]));
      await screen.pressStage('Join Server');
      expect(screen.hud('Server Links...'), isNull);
    });

    test('a long list scrolls', () async {
      final ScreenDriver screen = await _open(
        _motd(
          <Object?>[_entry('One')],
          <String, Object?>{
            'links': <Object?>[
              for (int at = 0; at < 16; at++)
                <String, Object?>{
                  'label': 'Link $at',
                  'url': 'https://a.example',
                },
            ],
          },
        ),
      );
      await screen.openPart(_linkAt(0));
      final HudDialog dialog = screen.onScreen.window! as HudDialog;
      expect(dialog.scrollsOn(screen.sheet), 16 * 22 - 2 - (240 - 66));
      bool stands(int at) =>
          screen.sheet.spots.any((HudSpot spot) => spot.id == _linkAt(at));
      expect((stands(0), stands(15)), (true, false));
      screen.page.run(
        () =>
            MotdPing.of(screen.session)
                .scroll(1000, dialog.scrollsOn(screen.sheet)),
      );
      await screen.settle();
      expect((stands(0), stands(15)), (false, true));
    });
  });

  group('a simulated request', () {
    final Map<String, Object?> document = _motd(
      <Object?>[
        _entry('For the event', <String, Object?>{
          'select': <String, Object?>{
            'hostnames': <Object?>['*.event.org'],
            'minProtocol': 770,
          },
          'icons': <Object?>['motd/event.png'],
        }),
        _entry('For all'),
      ],
      <String, Object?>{
        'rotation': <String, Object?>{'mode': 'first'},
        'links': <Object?>[
          <String, Object?>{'type': 'website', 'url': 'https://example.net'},
          <String, Object?>{'label': '&bMap', 'url': 'https://map.example.net'},
        ],
      },
    );

    test('picks the entry and says why', () async {
      final ScreenDriver screen = await _open(document);
      await screen.press('Sample');
      expect(screen.control('Server platform'), isNull);
      await screen.press('Simulate request selection');
      screen
        ..expectText('Selected entry 2; eligible responses: 1.')
        ..expectText('Original server icon')
        ..expectText('Website: https://example.net')
        ..expectText('Map: https://map.example.net');
      expect(screen.page.outline, contains('For all'));
      await screen.edit('Requested hostname', 'play.event.org');
      screen
        ..expectText('Selected entry 1; eligible responses: 2.')
        ..expectText('motd/event.png');
      await screen.choose('Server platform', 'Spigot');
      // Spigot does not know the protocol and has no links.
      screen.expectText('Selected entry 2; eligible responses: 1.');
      expect(screen.shows('Website: https://example.net'), isFalse);
    });

    test('refuses a time and a protocol that are none', () async {
      final ScreenDriver screen = await _open(document);
      await screen.press('Sample');
      await screen.press('Simulate request selection');
      await screen.edit('Request instant', '18:00');
      screen.expectText('Use a time such as 2026-01-31T18:00:00Z.');
      await screen.edit('Request instant', '2026-01-31T18:00:00+01:00');
      expect(
        MotdRequest.timeOf(screen.session),
        DateTime.utc(2026, 1, 31, 17).millisecondsSinceEpoch,
      );
      await screen.edit('Client protocol number', 'new');
      screen.expectText('Enter a whole number');
    });

    test('is only there in Advanced', () async {
      final ScreenDriver screen = await _open(document);
      await screen.press('Sample');
      await screen.press('Simulate request selection');
      await screen.key('Escape');
      screen.page.run(() => screen.session.setMode(EditorMode.simple));
      await screen.settle();
      await screen.press('Sample');
      expect(screen.control('Simulate request selection'), isNull);
      expect(screen.page.outline, contains('For the event'));
    });
  });

  test('another version stands in red for the count', () async {
    final ScreenDriver screen = await _open(
      _motd(<Object?>[
        _entry('One', <String, Object?>{'version': 'Garden 26.4'}),
      ]),
    );
    expect(_list(screen).answer.version, isNull);
    await screen.press('Sample');
    await screen.press('Simulate request selection');
    expect(_list(screen).answer.version, isNull);
    await screen.edit('Client protocol number', '770');
    final HudLine version = _list(screen).answer.version!;
    expect(version.plain, 'Garden 26.4');
    expect(version.runs.single.color, 0xFF5555);
  });

  group('counts', () {
    test('a mode brings its value along', () async {
      final ScreenDriver screen = await _open(_motd(<Object?>[_entry('One')]));
      await screen.openPart(_entryAt(0));
      await screen.press('Counts');
      expect(screen.control('Online count value'), isNull);
      await screen.choose('Online count mode', 'Offset');
      await screen.edit('Online count value', '10');
      screen.expectText('96/250');
      await screen.choose('Maximum count mode', 'Fixed');
      await screen.edit('Maximum count value', '500');
      screen.expectText('96/500');
      await screen.press('Hide player counts');
      screen.expectText('???');
      expect(screen.file('entries[0].counts'), <String, Object?>{
        'onlineMode': 'offset',
        'onlineValue': 10,
        'maximumMode': 'fixed',
        'maximumValue': 500,
        'hide': true,
      });
    });
  });

  test('weekdays, hosts and bounds of an entry', () async {
    final ScreenDriver screen = await _open(_motd(<Object?>[_entry('One')]));
    await screen.openPart(_entryAt(0));
    await screen.press('When');
    await screen.press('Sunday');
    await screen.press('Monday');
    await screen.edit('Minimum protocol', '770');
    await screen.edit('Start time', '18:00');
    await screen.edit('End time', '23:00');
    expect(screen.file('entries[0].select'), <String, Object?>{
      'days': <Object?>[1, 7],
      'minProtocol': 770,
      'startTime': '18:00',
      'endTime': '23:00',
    });
    await screen.edit('Minimum protocol', '');
    expect(screen.file('entries[0].select.minProtocol'), isNull);
  });

  group('links', () {
    test('a wording leaves nothing of the other behind', () async {
      final ScreenDriver screen = await _open(_motd(<Object?>[_entry('One')]));
      await screen.add('links');
      expect(screen.session.ui.part, _linkAt(0));
      await screen.choose('Type', 'Support');
      await screen.edit('Address', 'https://example.net/help');
      expect(screen.file('links[0]'), <String, Object?>{
        'type': 'support',
        'url': 'https://example.net/help',
      });
      await screen.press('My own label');
      expect(screen.control('Type'), isNull);
      await screen.edit('Label', '&bHelp');
      expect(screen.file('links[0]'), <String, Object?>{
        'label': '&bHelp',
        'url': 'https://example.net/help',
      });
      expect(screen.parts('links').single.line.name, 'Help');
      await screen.press('Client label');
      expect(screen.file('links[0]'), <String, Object?>{
        'type': 'website',
        'url': 'https://example.net/help',
      });
    });

    test('there is one list, also when it stands on its own', () async {
      final ScreenDriver screen = await _open(
        _motd(
          <Object?>[_entry('One')],
          <String, Object?>{
            'links': <Object?>[
              <String, Object?>{'type': 'news', 'url': 'https://a.example'},
              <String, Object?>{'type': 'forums', 'url': 'https://b.example'},
            ],
          },
        ),
      );
      await screen.press('Server links');
      expect(screen.control('Publish server links'), isNull);
      await screen.press('Manage links independently');
      expect(screen.parts('links'), hasLength(2));
      await screen.press('Publish server links');
      expect(screen.file('serverLinks.enabled'), isFalse);

      screen.page.run(
        () => screen.session.parts!.move(screen.parts('links').last, 0),
      );
      await screen.settle();
      expect(screen.file('serverLinks.links[0].type'), 'forums');
      expect(screen.file('links[0].type'), 'news');
      await screen.add('links');
      expect(screen.file('serverLinks.links[2].type'), 'website');

      await screen.openPart(PartRef.document);
      await screen.press('Manage links independently');
      expect(screen.file('serverLinks'), isNull);
      expect(screen.parts('links'), hasLength(2));
    });

    test('there are 16 at most', () async {
      final ScreenDriver screen = await _open(
        _motd(
          <Object?>[_entry('One')],
          <String, Object?>{
            'links': <Object?>[
              for (int at = 0; at < 16; at++)
                <String, Object?>{'type': 'news', 'url': 'https://a.example'},
            ],
          },
        ),
      );
      await screen.add('links');
      expect(screen.parts('links'), hasLength(16));
      screen.expectText('At most 16');
    });
  });

  group('a server icon', () {
    for (final (String what, PartRef part, String field)
        in <(String, PartRef, String)>[
          ('of the document', PartRef.document, 'favicon'),
          ('of an entry', _entryAt(0), 'entries[0].favicon'),
        ]) {
      test('$what is uploaded with its 64 pixels, in one step', () async {
        final ScreenDriver screen = await _open(
          _motd(<Object?>[_entry('One')]),
        );
        await screen.openPart(part);
        if (part != PartRef.document) await screen.pressGroup('Server icon');
        await _upload(screen, _png('logo.png', 64));
        final StoredImage kept = screen.session.open!.images.images.single;
        expect((kept.width, kept.height), (64, 64));
        expect(screen.file(field), kept.path);
        expect(
          _list(screen).answer.icon,
          kept.dataUri,
          reason: 'the stage draws it',
        );
        await screen.key('z', mod: true);
        expect(screen.file(field), isNull);
      });
    }

    test('of another size is refused', () async {
      final ScreenDriver screen = await _open(_motd(<Object?>[_entry('One')]));
      await _upload(screen, _png('logo.png', 32));
      screen.expectText(
        '"logo.png" is 32x32; a server icon must be exactly 64x64.',
      );
      expect(screen.session.open!.images.images, isEmpty);
      expect(screen.file('favicon'), isNull);
    });
  });

  test('an icon that is not here leaves a sign in its place', () async {
    final ScreenDriver screen = await _open(
      _motd(<Object?>[_entry('One')], <String, Object?>{'favicon': 'none.png'}),
    );
    expect(_list(screen).answer.icon, isNull);
    expect(_answer(screen), contains('One'));
  });
}
