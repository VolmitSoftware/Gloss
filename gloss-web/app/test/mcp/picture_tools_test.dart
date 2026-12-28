import 'dart:convert';

import 'package:block_stage/block_stage.dart' show Eye;
import 'package:gloss_editor/host/page_pictures.dart';
import 'package:gloss_editor/services/tab_lock.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import '../support/test_link.dart';

const String _shop = 'menus/shop.json';
const String _board = 'boards/board.json';
const String _sign = 'holograms/sign.json';
const String _wave = 'animations/wave.json';
const String _drops = 'real-drops/default.json';

final TestDocuments _documents = <String, (WorkspaceDocKind, Json)>{
  'shop': fixture(WorkspaceDocKind.menu),
  'sign': fixture(WorkspaceDocKind.hologram),
  'board': fixture(WorkspaceDocKind.scoreboard),
  'wave': fixture(WorkspaceDocKind.animation),
  'real-drops': fixture(WorkspaceDocKind.realDrops),
};

void main() {
  late ScreenDriver screen;

  Future<Json> render(
    String path, [
    Json arguments = const <String, Object?>{},
  ]) => screen.call('render', <String, Object?>{'path': path, ...arguments});
  Future<String> refused(
    String path, [
    Json arguments = const <String, Object?>{},
  ]) => screen.refusal('render', <String, Object?>{'path': path, ...arguments});
  StageLayers layers() => screen.host.pagePictures.layers!;
  WorldLayer world() => layers().layers.whereType<WorldLayer>().single;

  /// Where the eye stands and looks, for a comparison.
  List<double> eye() {
    final Eye eye = world().eye;
    return <double>[eye.place.x, eye.place.y, eye.place.z, eye.yaw, eye.pitch];
  }

  test('should draw every kind of document', () async {
    screen = await ScreenDriver.open(host: await fixtureHost());
    await screen.allow(Access.read);
    final Json all = await screen.call('list', <String, Object?>{'limit': 200});
    for (final Object? each in all['items']! as List<Object?>) {
      final Json document = each! as Json;
      final Json answer = await render(document['path']! as String);
      if (answer.containsKey('nothing')) {
        expect(answer['nothing'], isNotEmpty);
        // Only these fixtures have nothing to see.
        expect(document['kind'], anyOf('panel', 'names', 'strings'));
        continue;
      }
      expect(answer, containsPair('png', isNotEmpty), reason: '$document');
      expect(layers().layers, isNotEmpty, reason: '$document');
    }
  });

  group('with a few documents', () {
    setUp(() async => screen = await screenWith(_documents));

    test('should say what is drawn, in the size that was asked for', () async {
      final Json answer = await render(_shop, <String, Object?>{
        'width': 640,
        'height': 360,
      });
      expect(answer, containsPair('path', _shop));
      expect(answer, containsPair('width', 640));
      expect(answer, containsPair('height', 360));
      expect(base64Decode(answer['png']! as String).take(4), <int>[
        0x89,
        0x50,
        0x4E,
        0x47,
      ]);
      expect(world().box.width, 640);
      expect(layers().background, startsWith('#'));
    });

    test('should draw for the player of the call', () async {
      expect(
        (await render(_board, <String, Object?>{
          'sample': <String, Object?>{'name': 'Magda'},
        }))['texts'],
        contains('Welcome, Magda'),
      );
      expect(screen.session.sample.name, 'Builder');
      expect((await render(_board))['texts'], contains('Welcome, Builder'));
    });

    test('should know what a kind asks about the player', () async {
      Json more(Json values) => <String, Object?>{
        'sample': <String, Object?>{'more': values},
      };
      final Json answer = await render(
        _drops,
        more(<String, Object?>{'item': 'DIAMOND', 'amount': 3, 'water': true}),
      );
      expect(answer, contains('png'));
      expect(
        await refused(_drops, more(<String, Object?>{'colour': 'red'})),
        allOf(contains('colour'), contains('amount (1 to 99)')),
      );
      expect(
        await refused(_drops, more(<String, Object?>{'amount': 'many'})),
        contains('amount (1 to 99)'),
      );
      expect(
        await refused(_wave, more(<String, Object?>{'amount': 1})),
        'This kind of document asks nothing more about the player.',
      );
    });

    test('should turn, tilt and zoom from the usual view', () async {
      await render(_sign);
      final List<double> usual = eye();
      await render(_sign, <String, Object?>{'turn': 90, 'tilt': 45});
      expect(eye()[3] - usual[3], closeTo(90, .01));
      expect(eye()[4], closeTo(45, .01));
      await render(_sign, <String, Object?>{'zoom': 2});
      expect(eye().sublist(3), usual.sublist(3));
      expect(eye().take(3), isNot(usual.take(3)));
    });

    test('should look from the eyes of the player', () async {
      await render(_sign, <String, Object?>{'player': true});
      expect(world().eye.place.y, closeTo(1.62, .01));
      expect(
        await refused(_sign, <String, Object?>{'player': true, 'zoom': 2}),
        'This view does not zoom. Leave zoom out.',
      );
      expect(
        await refused(_board, <String, Object?>{'player': true}),
        'This stage has one view only. Leave player out.',
      );
      expect(
        await refused(_board, <String, Object?>{'turn': 10}),
        'The camera of this stage does not turn. Leave turn and tilt out.',
      );
    });

    test('should show Play as a player meets it', () async {
      expect((await render(_shop))['texts'], isEmpty);
      expect(
        await refused(_shop, <String, Object?>{'turn': 10}),
        'The camera of this stage does not turn. Leave turn and tilt out.',
      );
      const Json play = <String, Object?>{'tab': 'play'};
      expect((await render(_shop, play))['texts'], isNotEmpty);
      final List<double> usual = eye();
      await render(_shop, <String, Object?>{...play, 'turn': 30});
      expect(eye()[3] - usual[3], closeTo(30, .01));
      await render(_shop, <String, Object?>{...play, 'player': true});
      expect(world().eye.place.y, closeTo(1.62, .01));
      expect(await refused(_sign, play), '$_sign has no Play. Leave tab out.');
    });

    test('should take the time of day and the tick', () async {
      await render(_sign, <String, Object?>{'time': 18000});
      expect(world().stage.sky!.dayTime, 18000);
      final Set<Object?> captions = <Object?>{
        for (final int tick in <int>[0, 5, 10, 15, 20])
          (await render(_wave, <String, Object?>{'tick': tick}))['caption'],
      };
      expect(captions.length, greaterThan(1));
    });

    test('should give the same picture again', () async {
      await render(_sign);
      final List<double> first = eye();
      final double time = world().time;
      await screen.call('render', <String, Object?>{'path': _wave});
      await screen.wait(const Duration(seconds: 3));
      await render(_sign);
      expect(eye(), first);
      expect(world().time, time);
    });

    test('should say why there is nothing to see', () async {
      await screen.allow(Access.edit);
      await screen.change(_sign, 'add', '/show', value: 'false');
      final Json answer = await render(_sign);
      expect(answer['nothing'], isNotEmpty);
      expect(answer, isNot(contains('png')));
    });

    test('should say what the browser cannot do', () async {
      screen.host.pagePictures.draws = false;
      expect(await refused(_shop), startsWith('This browser cannot draw 3D.'));
      screen.host.world.state = WorldPackState.failed;
      expect(
        await refused(_shop),
        startsWith('The models of the game did not load.'),
      );
      expect(await refused('menus/none.json'), startsWith('No document'));
      expect(
        await refused(_shop, <String, Object?>{'at': '/components/99'}),
        isNotEmpty,
      );
    });

    test('should show the stage of the page', () async {
      expect(await screen.refusal('viewport'), startsWith('No stage shows.'));
      screen.host.pagePictures.onPage = PagePicture(
        base64Decode('iVBORw0KGgo='),
        800,
        500,
        missing: const <String>{'items'},
      );
      final Json answer = await screen.call('viewport');
      expect(answer, containsPair('document', _shop));
      expect(answer, containsPair('width', 800));
      expect(answer, containsPair('png', 'iVBORw0KGgo='));
      expect(answer['notes'], <String>[
        'Texture items did not arrive in time.',
      ]);
    });
  });

  test('should show the part at a place', () async {
    screen = await screenWith(<String, (WorkspaceDocKind, Json)>{
      'board': fixture(WorkspaceDocKind.scoreboard, <String, Object?>{
        'variants': <Json>[
          <String, Object?>{
            'id': 'other',
            'when': 'false',
            'presentation': <String, Object?>{
              'title': 'Another title',
              'lines': <String>['Another line'],
            },
          },
        ],
      }),
    });
    expect((await render(_board))['texts'], isNot(contains('Another line')));
    expect(
      (await render(_board, <String, Object?>{'at': '/variants/0'}))['texts'],
      contains('Another line'),
    );
  });

  test('should leave the page of the person alone', () async {
    final _HeldTabs tabs = _HeldTabs();
    screen = await ScreenDriver.open(
      host: await fixtureHost(host: MemoryHost(tabs: tabs)),
    );
    await screen.allow(Access.read);
    await screen.focus('Search');
    final EditorStore store = screen.session.open!.store;
    List<Object?> page() => <Object?>[
      Map<String, String>.of(screen.host.storage.values),
      screen.host.routes.location,
      screen.host.page.title,
      screen.host.page.stamped,
      screen.host.link.sockets.length,
      screen.page.window.clipboard,
      Map<String, String>.of(screen.page.window.remembered),
      screen.focusedName,
      screen.page.messages.length,
      screen.session.sample.revision,
      screen.session.ui.part,
      screen.session.playback.length,
      store.workspace.activeId,
      store.documentRevision,
      store.canUndo,
      tabs.held,
      screen.page.outline,
    ].map((Object? each) => '$each').toList();

    final List<Object?> before = page();
    final List<Object?> meanwhile = <Object?>[];
    screen.host.pagePictures.meanwhile = () => meanwhile
      ..clear()
      ..addAll(page());
    for (final WorkspaceDoc each in store.workspace.docs) {
      await render(
        screen.session.documents.pathOf(each) ?? each.id,
        <String, Object?>{
          'sample': <String, Object?>{'name': 'Magda'},
          'time': 18000,
        },
      );
      expect(page(), before, reason: each.title);
    }
    expect(meanwhile, before);
  });
}

/// Knows which workspaces the tab holds.
final class _HeldTabs implements TabLock {
  final Set<String> held = <String>{};

  @override
  void hold(String name, TabLockEvents events) {
    held.add(name);
    events.onHeld();
  }

  @override
  void takeOver(String name) => held.add(name);

  @override
  void release(String name) => held.remove(name);
}
