/// Images: pictures come in, get another name and go, and the documents that
/// show them follow.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/dialogs/image_use.dart';
import 'package:gloss_editor/services/image_library.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as image;
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import 'pictures.dart';

String _showing(String path) => jsonEncode(<String, Object?>{
  'offset': <num>[0, 0, 0],
  'components': <Object?>[
    <String, Object?>{
      'id': 'coin',
      'offset': <num>[0, 0, 0],
      'data': <String, Object?>{
        'type': 'decoration',
        'icon': <String, Object?>{'type': 'textImage', 'path': path},
      },
    },
  ],
});

Future<ScreenDriver> _open({
  http.Client? web,
  double width = 1440,
  PngImages pictures = const PngImages(),
}) async {
  final MemoryHost host = MemoryHost(images: pictures, web: web);
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  for (final String title in <String>['Bank', 'Shop']) {
    workspace.create(
      title: title,
      json: _showing('coin.png'),
      kind: WorkspaceDocKind.menu,
    );
  }
  await workspace.writesSettled;
  workspace.dispose();
  return ScreenDriver.open(host: host, width: width);
}

Future<void> _images(
  ScreenDriver screen, {
  void Function(List<StoredImage>)? onUse,
  bool several = false,
}) async {
  screen.page.run(
    () => screen.session.dialogs.images(onUse: onUse, several: several),
  );
  await screen.settle();
}

Future<void> _upload(ScreenDriver screen, List<PageFile> files) async {
  final int before = screen.session.open!.images.images.length;
  screen.page.desk.picks.add(files);
  await screen.press('Upload');
  await screen.until(() => screen.session.open!.images.images.length > before);
  await screen.settle();
}

PageFile _png(String name) => PageFile.memory(name, onePixel);

void main() {
  test('names in a text are found, addresses are not', () {
    expect(
      imagesIn(
        r'{"path":"a/b.png","text":"say \"x.png\"","web":"https://x.y/z.png"}',
      ),
      <String>{'a/b.png'},
    );
  });

  test('uploads are listed, and a file that is none says so', () async {
    final ScreenDriver screen = await _open();
    await _images(screen);
    screen.expectText('No images yet');
    // There is nothing to search or to save before the first one.
    expect(screen.shows('Search images'), isFalse);
    expect(screen.shows('Download all'), isFalse);
    await _upload(screen, <PageFile>[
      _png('coin.png'),
      PageFile.memory('notes.txt', Uint8List.fromList(utf8.encode('hello'))),
    ]);
    screen
      ..expectText('coin.png')
      ..expectText('Added 1 image')
      ..expectText('1 of 2 images were not added')
      ..expectText('"notes.txt" is not an image.')
      ..expectText('Download all');
    await screen.type('Search images', 'zzz');
    screen.expectText('Nothing matches');
  });

  test('a message about many made smaller names two of them', () async {
    final ScreenDriver screen = await _open(
      pictures: const PngImages(size: 32),
    );
    await _images(screen);
    await _upload(screen, <PageFile>[
      for (final String name in <String>['a', 'b', 'c', 'd']) _png('$name.png'),
    ]);
    screen.expectText(
      'Added 4 images. Resized "a.png" from 32x32 to 16x16 for Gloss. '
      'Resized "b.png" from 32x32 to 16x16 for Gloss. +2',
    );
  });

  test('another name reaches every document that shows it', () async {
    final ScreenDriver screen = await _open();
    final Workspace workspace = screen.session.open!.workspace;
    await _images(screen);
    await _upload(screen, <PageFile>[_png('coin.png')]);
    screen.expectText('used by 2');
    await screen.press('More, coin.png');
    await screen.press('Rename');
    await screen.edit('Path', 'money/gold');
    screen.expectText('money/gold.png');
    screen.session.open!.store.flushAutosave();
    for (final WorkspaceDoc doc in workspace.docs) {
      expect(imagesIn(doc.json), <String>{'money/gold.png'});
    }
  });

  test('a deleted picture comes back with Undo', () async {
    final ScreenDriver screen = await _open();
    final ImageLibrary images = screen.session.open!.images;
    await _images(screen);
    await _upload(screen, <PageFile>[_png('coin.png')]);
    await screen.press('More, coin.png');
    await screen.press('Delete');
    expect(images.images, isEmpty);
    await screen.press('Undo');
    expect(images.images.single.path, 'coin.png');
    expect(screen.page.widgets<ImagesDialog>(), isNotEmpty);
  });

  test('the documents that use a picture can be opened from it', () async {
    final ScreenDriver screen = await _open();
    final Workspace workspace = screen.session.open!.workspace;
    await _images(screen);
    await _upload(screen, <PageFile>[_png('coin.png')]);
    final WorkspaceDoc other = workspace.docs.firstWhere(
      (WorkspaceDoc doc) => doc.id != workspace.activeId,
    );
    await screen.press('coin.png: used by 2');
    await screen.press(other.title);
    expect(workspace.activeId, other.id);
    expect(screen.page.widgets<ImagesDialog>(), isEmpty);
  });

  for (final double width in <double>[1440, 390]) {
    test('as a picker it hands over what was chosen at $width', () async {
      final ScreenDriver screen = await _open(width: width);
      List<StoredImage>? used;
      await _images(screen, onUse: (List<StoredImage> images) => used = images);
      expect(screen.enabled('Use image'), isFalse);
      await _upload(screen, <PageFile>[_png('a.png'), _png('b.png')]);
      await screen.press('b.png');
      await screen.press('Use image');
      expect(used!.single.path, 'b.png');
      expect(screen.page.widgets<ImagesDialog>(), isEmpty);
    });
  }

  test('the frames of an animation are chosen together', () async {
    final ScreenDriver screen = await _open();
    List<StoredImage>? used;
    await _images(
      screen,
      several: true,
      onUse: (List<StoredImage> images) => used = images,
    );
    await _upload(screen, <PageFile>[_png('one.png'), _png('two.png')]);
    await screen.press('Use 2 frames');
    expect(used, hasLength(2));
  });

  test('a head is made from the skin of a player', () async {
    final List<Uri> asked = <Uri>[];
    final Uint8List skin = image.encodePng(
      image.fill(
        image.Image(width: 64, height: 64, numChannels: 4),
        color: image.ColorRgba8(120, 80, 40, 255),
      ),
    );
    final ScreenDriver screen = await _open(
      web: MockClient((http.Request request) async {
        asked.add(request.url);
        return http.Response.bytes(
          skin,
          200,
          headers: const <String, String>{'content-type': 'image/png'},
        );
      }),
    );
    await _images(screen);
    expect(screen.enabled('Add head'), isFalse);
    await screen.type('Head by name', 'Notch');
    await screen.press('Add head');
    await screen.until(() => screen.session.open!.images.images.isNotEmpty);
    await screen.settle();
    expect(asked.single, Uri.parse('https://minotar.net/skin/Notch.png'));
    screen
      ..expectText('heads/notch-head.png')
      ..expectText('from minotar.net');
  });
}
