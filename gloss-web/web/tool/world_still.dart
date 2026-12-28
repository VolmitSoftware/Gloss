/// Draws the meadow of the stages for pages that cannot draw it themselves.
/// `tool/world_still.cjs` runs it and saves the picture.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:block_stage/block_stage.dart';
import 'package:block_stage/web.dart';
import 'package:gloss_editor/stage/world_meadow.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor_site/app_files.dart';
import 'package:gloss_editor_site/world/world_textures.dart';
import 'package:web/web.dart' as web;

@JS('worldStill')
external set _worldStill(JSFunction value);

/// From the eyes of somebody who looks to the north, over an empty meadow.
final Eye _eye = Eye.towards(
  MeadowPlace.spawn + const Vector3(0, 1.62, 6),
  MeadowPlace.spawn + const Vector3(0, 1.3, -4),
  fieldOfView: 60,
);

Future<JSString> _picture(double width, double height) async {
  final BrowserWorldPack pack = BrowserWorldPack(const BrowserFiles());
  await pack.load();
  final StagePainter painter = StagePainter.on(web.HTMLCanvasElement())!;
  await pack.textures!.giveTo(painter.textures);
  final WorldModels models = pack.models;
  final Stage stage = Stage(font: models.font, particles: models.particles)
    ..sky = const StageSky()
    ..ground = models.meadow;
  final StagePicture picture = await painter.picture(
    stage,
    eye: _eye,
    time: 0,
    width: width,
    height: height,
  );
  painter.dispose();
  if (picture.missing.isNotEmpty) throw StateError('No ${picture.missing}');
  return base64Encode(picture.png).toJS;
}

void main() => _worldStill = ((JSNumber width, JSNumber height) => _picture(
  width.toDartDouble,
  height.toDartDouble,
).toJS).toJS;
