import 'dart:typed_data';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:block_stage/block_stage.dart' hide TextRun;
import 'package:gloss_editor/host/page_pictures.dart';
import 'package:gloss_editor/mcp/stage_copy.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart' show HudView;
import 'package:gloss_editor/stage/playback.dart' show PlayMark;

import '../support/recording_brush.dart';

/// All that a stage draws, as text. Two pictures that differ in anything have
/// two prints.
String stagePrint(StageCopy copy) {
  final StringBuffer out = StringBuffer();
  final StageLayers layers = copy.layers();
  for (final StageLayer layer in layers.layers) {
    switch (layer) {
      case WorldLayer(:final StageFrame frame):
        framePrint(frame, out);
      case PaintedLayer(:final LayerBox box):
        final RecordingBrush brush = RecordingBrush(
          width: box.width,
          height: box.height,
        );
        copy.page.run(() => layer.picture.paint(brush, box.width, box.height));
        brush.calls.forEach(out.writeln);
    }
    if (layer.blurs) out.writeln('blurs');
  }
  for (final TextRun text in copy.page.widgets<TextRun>()) {
    out.writeln('text ${text.text}');
  }
  copy.texts.forEach(out.writeln);
  // What a slot says only comes up under the pointer.
  for (final HudView screen in copy.page.widgets<HudView>()) {
    final HudSheet sheet = HudSheet(
      HudPack.of(copy.session.host).font!,
      480,
      360,
    );
    copy.page.run(() => screen.now().lay(sheet));
    for (final HudSpot spot in sheet.spots) {
      out.writeln('spot ${spot.label}');
    }
  }
  for (final PlayMark mark in copy.session.playback.marks) {
    out.writeln('${mark.tick} ${mark.words}');
  }
  out
    ..writeln(copy.nothing)
    ..writeln(copy.caption);
  return '$out';
}

void framePrint(StageFrame frame, StringBuffer out) {
  void numbers(String name, List<Object?> values) => out
    ..write(name)
    ..write(' ')
    ..writeln(values.map(_short).join(' '));
  numbers('eye', <Object?>[..._place(frame.eye.place), frame.eye.yaw]);
  if (frame.sky case final SkyPicture sky) {
    numbers('sky', <Object?>[
      sky.zenith,
      sky.fog,
      sky.band,
      sky.clouds,
      sky.sunAngle,
      sky.stars,
      sky.viewDistance,
    ]);
  }
  for (final (String name, List<MeshDraw> draws) in <(String, List<MeshDraw>)>[
    ('solid', frame.solids),
    ('mixed', frame.mixed),
    ('through', frame.through),
  ]) {
    for (final MeshDraw draw in draws) {
      numbers(name, <Object?>[
        draw.texture,
        draw.order,
        draw.light?.sky,
        draw.light?.block,
        draw.sides,
        draw.tint,
        draw.ink,
        draw.plate,
        draw.hurt,
        draw.glint,
        draw.glow,
        draw.scaleV,
        draw.shiftV,
        for (final Mesh mesh in draw.meshes) _bytes(mesh.vertices),
        for (final Matrix4 matrix in draw.matrices) ..._matrix(matrix),
      ]);
    }
  }
  if (frame.shadows case final Mesh shadows) {
    numbers('shadows', <Object?>[_bytes(shadows.vertices)]);
  }
  for (final ParticleBatch batch in frame.particles) {
    numbers('particles', <Object?>[
      batch.texture,
      batch.count,
      _bytes(batch.bytes),
    ]);
  }
  for (final LineDraw line in frame.lines) {
    numbers('line', <Object?>[line.colour, line.width, ...line.ends]);
  }
  for (final Drawn drawn in frame.drawn) {
    numbers('drawn', <Object?>[
      drawn.key,
      drawn.text,
      drawn.plate,
      drawn.glow,
      drawn.opacity,
      drawn.colour,
      ..._place(drawn.place),
    ]);
  }
}

List<double> _place(Vector3 it) => <double>[it.x, it.y, it.z];
List<double> _matrix(Matrix4 it) => it.storage;

final Expando<int> _known = Expando<int>();
int _bytes(Uint8List bytes) => _known[bytes] ??= () {
  int hash = 0x811C9DC5;
  for (final int byte in bytes) {
    hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}();

String _short(Object? value) =>
    value is double ? value.toStringAsFixed(4) : '$value';
