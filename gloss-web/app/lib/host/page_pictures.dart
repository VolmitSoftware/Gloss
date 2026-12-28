import 'dart:typed_data';

import 'package:block_stage/block_stage.dart' show Eye, Stage, StageFrame;

import '../stage/slots.dart';

/// Pictures of what the editor draws, as PNG files.
abstract interface class PagePictures {
  /// The stage on the page as it is now. Null when none shows.
  Future<PagePicture?> shown();

  /// The layers that [draw] answers, while the page keeps what it shows. It is
  /// asked at least twice, because a screen knows its size only after it was
  /// painted, and again when a picture arrives late. Null in a browser that
  /// cannot draw a world.
  Future<PagePicture?> stage(StageLayers Function() draw);
}

final class PagePicture {
  const PagePicture(
    this.png,
    this.width,
    this.height, {
    this.missing = const <String>{},
  });

  final Uint8List png;
  final int width, height;

  /// Textures that did not come in time and are not in the picture.
  final Set<String> missing;
}

/// What a stage is made of, from the back to the front.
final class StageLayers {
  const StageLayers(
    this.width,
    this.height,
    this.layers, {
    required this.background,
  });

  final double width, height;
  final List<StageLayer> layers;

  /// The color under all of them, as a `Brush` takes it.
  final String background;
}

typedef LayerBox = ({double left, double top, double width, double height});

sealed class StageLayer {
  const StageLayer(this.box, {this.blurs = false});

  final LayerBox box;

  /// Whether it lies behind a window of the game, which blurs what is there.
  final bool blurs;
}

final class WorldLayer extends StageLayer {
  const WorldLayer(super.box, this.stage, this.eye, this.time, {super.blurs});

  final Stage stage;
  final Eye eye;

  /// In ticks.
  final double time;

  StageFrame get frame => StageFrame.of(
    stage,
    eye: eye,
    time: time,
    width: box.width,
    height: box.height,
  );
}

final class PaintedLayer extends StageLayer {
  const PaintedLayer(super.box, this.picture, {super.blurs});

  final DrawnPicture picture;
}
