import 'dart:typed_data';

import 'package:gloss_editor/host/page_pictures.dart';

import 'recording_brush.dart';

/// Pictures without pixels: it paints as the browser does, and keeps what it
/// was given.
final class MemoryPagePictures implements PagePictures {
  /// What the page shows. Null for a page without a stage.
  PagePicture? onPage;

  /// Whether a world can be drawn.
  bool draws = true;

  /// The last stage.
  StageLayers? layers;

  /// Runs while a picture is made.
  void Function()? meanwhile;

  static final Uint8List _png = Uint8List.fromList(<int>[
    ...<int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
  ]);

  @override
  Future<PagePicture?> shown() async => onPage;

  @override
  Future<PagePicture?> stage(StageLayers Function() draw) async {
    if (!draws) return null;
    for (int round = 0; round < 2; round++) {
      final StageLayers now = layers = draw();
      final RecordingBrush brush = RecordingBrush(
        width: now.width,
        height: now.height,
      );
      for (final StageLayer layer in now.layers) {
        switch (layer) {
          case WorldLayer():
            layer.frame;
          case PaintedLayer(:final LayerBox box):
            layer.picture.paint(brush, box.width, box.height);
        }
      }
      meanwhile?.call();
      await Future<void>.delayed(Duration.zero);
    }
    return PagePicture(_png, layers!.width.round(), layers!.height.round());
  }
}
