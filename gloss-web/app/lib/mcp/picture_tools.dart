/// Pictures of the page, and of single documents off the page.
library;

import 'dart:convert';

import 'package:mcp_link/mcp_link.dart';

import '../host/page_pictures.dart';
import '../property/specs.dart' show KindSpec;
import '../session/editor_session.dart';
import '../stage/hud/hud_pack.dart';
import '../stage/world_pack.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'sample_values.dart';
import 'stage_copy.dart';
import 'view_tools.dart';
import 'workspace_files.dart';

final class PictureTools {
  const PictureTools(this._files, this._views);

  final WorkspaceFiles _files;
  final ViewTools _views;

  EditorSession get _session => _files.session;

  Future<Json> viewport() async {
    final PagePicture? picture = await _session.host.pagePictures.shown();
    if (picture == null) {
      throw const Refusal(
        'No stage shows. Open a document or the World with gloss_open, or draw a document with gloss_render.',
      );
    }
    return <String, Object?>{..._views.views(), ..._answer(picture)};
  }

  static const int _width = 960, _height = 720;

  Future<Json> render(ToolCall call) async {
    final WorkspaceDoc document = await _files.documentAt(call.text('path')!);
    final String path = _files.pathOf(document);
    final String? at = call.text('at');
    final Json? file = at == null ? null : _files.neededFile(document);
    if (at != null) readAt(file, at);
    final bool inPlay = call.text('tab') == 'play';
    await _files.listsRead();
    await _bringGame();
    call.check();
    final StageCopy copy = StageCopy(
      _session,
      document,
      width: (call.whole('width') ?? _width).toDouble(),
      height: (call.whole('height') ?? _height).toDouble(),
      inPlay: inPlay,
    );
    try {
      final EditorStore store = copy.session.open!.store;
      if (store.unread != null) {
        throw Refusal(
          '$path cannot be drawn before its text can be read. gloss_validate says what is wrong.',
        );
      }
      if (inPlay && !store.supportsView(EditorView.preview)) {
        throw Refusal('$path has no Play. Leave tab out.');
      }
      _set(copy, call, document, file);
      copy.layers();
      if (copy.nothing case final String nothing) {
        return <String, Object?>{'path': path, 'nothing': nothing};
      }
      final PagePicture? picture = await _session.host.pagePictures.stage(
        copy.layers,
      );
      if (picture == null) {
        throw const Refusal(
          'This browser cannot draw 3D. Ask the person to turn on hardware acceleration.',
        );
      }
      return <String, Object?>{
        'path': path,
        'caption': ?copy.caption,
        'texts': copy.texts,
        ..._answer(picture),
      };
    } finally {
      copy.close();
    }
  }

  /// The page of a copy has a clock of its own, on which nothing is ever read
  /// from a file.
  Future<void> _bringGame() async {
    final WorldPack world = _session.host.world;
    await world.load();
    if (world.state != WorldPackState.ready) {
      throw const Refusal(
        'The models of the game did not load. Ask the person to reload the page.',
      );
    }
    await HudPack.of(_session.host).readAll();
  }

  static void _set(
    StageCopy copy,
    ToolCall call,
    WorkspaceDoc document,
    Json? file,
  ) {
    final EditorSession session = copy.session;
    copy.page.run(() {
      if (call.text('at') case final String at) {
        showPlace(session, document, file, at);
      }
      final KindSpec spec = session.spec!;
      if (call.arguments['sample'] case final Json values) {
        fillSample(session.sample, values, spec);
      }
      if (call.whole('time') case final int time) session.sample.time = time;
      if (call.whole('tick') case final int tick) {
        session.playback.seek(tick.toDouble());
      }
    });
    final Object? player = call.arguments['player'];
    if (player is bool && !copy.lookAsPlayer(on: player)) {
      throw const Refusal('This stage has one view only. Leave player out.');
    }
    final num? turn = call.number('turn'),
        tilt = call.number('tilt'),
        zoom = call.number('zoom');
    if ((turn ?? tilt) != null && !copy.turns) {
      throw const Refusal(
        'The camera of this stage does not turn. Leave turn and tilt out.',
      );
    }
    if (zoom != null && !copy.zooms) {
      throw const Refusal('This view does not zoom. Leave zoom out.');
    }
    copy.look(
      turn: turn?.toDouble() ?? 0,
      tilt: tilt?.toDouble(),
      zoom: zoom?.toDouble() ?? 1,
    );
  }

  static Json _answer(PagePicture picture) => <String, Object?>{
    'width': picture.width,
    'height': picture.height,
    if (picture.missing.isNotEmpty)
      'notes': <String>[
        for (final String each in picture.missing)
          'Texture $each did not arrive in time.',
      ],
    'png': base64Encode(picture.png),
  };
}
