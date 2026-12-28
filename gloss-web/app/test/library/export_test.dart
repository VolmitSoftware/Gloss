/// Export: the open document or the whole workspace, and what is wrong with
/// either before somebody takes it to a server.
library;

import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show PageFile, SharedFile;
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_bundle.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

import 'package:gloss_editor/services/image_library.dart' show ImageUploads;

import 'pictures.dart';

/// A menu whose first part shows the picture `ui/coin.png`.
Future<ScreenDriver> _open({double width = 1440, bool picture = false}) async {
  final ScreenDriver screen = await ScreenDriver.open(
    host: await fixtureHost(
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.motd,
      ],
      host: MemoryHost(images: const PngImages()),
    ),
    width: width,
  );
  if (picture) await _showsPicture(screen, 'ui/coin.png');
  return screen;
}

Future<void> _showsPicture(ScreenDriver screen, String path) async {
  final EditorStore store = screen.session.open!.store;
  final Map<String, Object?> json =
      jsonDecode(store.codeText) as Map<String, Object?>;
  final Map<String, Object?> part =
      (json['components']! as List<Object?>).first! as Map<String, Object?>;
  (part['data']! as Map<String, Object?>)['icon'] = <String, Object?>{
    'type': 'textImage',
    'path': path,
  };
  screen.page.run(() => store.writeAuthored('picture', json, step: true));
  await screen.settle();
}

void main() {
  for (final double width in <double>[1440, 390]) {
    test(
      'the open document is saved under its server name at $width',
      () async {
        final ScreenDriver screen = await _open(width: width);
        screen.page.run(screen.session.dialogs.export);
        await screen.settle();
        final WorkspaceDoc menu = screen.session.open!.workspace.active!;
        screen
          ..expectText('plugins/Gloss/menus/${menu.runtimeId}.json')
          ..expectText('${menu.runtimeId}.json');
        expect(screen.shows('images.zip'), isFalse);
        await screen.press('Download');
        final SharedFile file = screen.page.desk.saved.single;
        expect(file.name, endsWith('.json'));
        expect(
          jsonDecode(utf8.decode(await file.bytes())),
          jsonDecode(screen.session.open!.store.codeText),
        );
        await screen.press('Copy');
        expect(
          jsonDecode(screen.page.window.clipboard!),
          jsonDecode(screen.session.open!.store.codeText),
        );
      },
    );
  }

  test('the pictures of the document go along as an archive', () async {
    final ScreenDriver screen = await _open(picture: true);
    screen.page.run(screen.session.dialogs.export);
    await screen.settle();
    screen
      ..expectText('1 image is not in this browser')
      ..expectText('plugins/Gloss/images');
    expect(screen.enabled('images.zip'), isFalse);

    screen.page.run(
      () => screen.session.open!.images.addFromFiles(<PageFile>[
        PageFile.memory('coin.png', onePixel),
      ]),
    );
    await screen.until(() => screen.session.open!.images.images.isNotEmpty);
    await _showsPicture(screen, screen.session.open!.images.images.first.path);
    expect(screen.shows('not in this browser'), isFalse);
    await screen.press('images.zip');
    await screen.until(() => screen.page.desk.saved.isNotEmpty);
    expect(screen.page.desk.saved.single.name, 'images.zip');
  });

  test('errors are said, and one button shows them', () async {
    final ScreenDriver screen = await _open();
    final EditorStore store = screen.session.open!.store;
    final Map<String, Object?> json =
        jsonDecode(store.codeText) as Map<String, Object?>;
    ((json['components']! as List<Object?>)[1]!
        as Map<String, Object?>)['data'] = <String, Object?>{
      'type': 'button',
      'icon': <String, Object?>{'type': 'text', 'text': 'Go'},
      'actions': <Object?>[
        <String, Object?>{'type': 'navigate', 'mode': 'push'},
      ],
    };
    screen.page.run(() => store.writeAuthored('no target', json, step: true));
    await screen.settle();
    screen.page.run(screen.session.dialogs.export);
    await screen.settle();
    screen.expectText('Gloss may refuse to load this file');
    await screen.press('Show problems');
    expect(screen.page.widgets<ExportDialog>(), isEmpty);
    expect(screen.session.ui.problemsOpen, isTrue);
  });

  test('the whole workspace comes back from its file', () async {
    final ScreenDriver screen = await _open();
    screen.page.run(() => screen.session.dialogs.export(whole: true));
    await screen.settle();
    screen
      ..expectText('gloss-workspace.json')
      ..expectText('2 documents');
    await screen.press('Download');
    final SharedFile file = screen.page.desk.saved.single;
    final WorkspaceBundleDecodeResult read = decodeWorkspaceBundle(
      utf8.decode(await file.bytes()),
      screen.session.open!.workspace,
    );
    expect(read.error, isNull);
    expect(read.workspaceCheck!.documentCount, 2);
  });
}
