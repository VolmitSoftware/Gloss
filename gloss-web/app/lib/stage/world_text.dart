import 'package:block_stage/block_stage.dart';

import '../logic/color_value.dart';
import '../logic/gloss_text.dart';
import '../logic/mc_text.dart';
import '../logic/world/hologram_box_layout.dart';
import '../logic/world/hologram_view.dart' show DisplayPose;
import '../model/gloss_hologram_box.dart';
import '../model/hui_icons.dart';

export '../logic/world/hologram_view.dart' show DisplayPose;

/// Lines of a document as the letters of a world.
List<List<TextRun>> rowsOf(Iterable<GlossLineRender> lines) => <List<TextRun>>[
  for (final GlossLineRender line in lines) runsOf(line),
];

List<TextRun> runsOf(GlossLineRender line) => <TextRun>[
  for (final GlossTextPiece piece in line.pieces)
    switch (piece) {
      GlossTextRun(:final McSpan span) => TextRun(
        span.text,
        colour: 0xFF000000 | span.color,
        bold: span.bold,
        italic: span.italic,
        underlined: span.underlined,
        struck: span.strikethrough,
        obfuscated: span.obfuscated,
      ),
      // What only the server knows stands there with its token.
      GlossPlaceholderChip(:final String token) => TextRun(
        token,
        colour: _token,
      ),
      GlossMetricChip(:final String token) => TextRun(token, colour: _token),
    },
];

const int _token = 0xFFE4D6FF;

/// How a display turns to its viewer. The server reads a word it does not know
/// as center.
Billboard billboardOf(String word) => switch (word.trim().toLowerCase()) {
  'fixed' => Billboard.fixed,
  'vertical' => Billboard.vertical,
  'horizontal' => Billboard.horizontal,
  _ => Billboard.center,
};

TextAlign alignOf(String word) => switch (word.trim().toLowerCase()) {
  'left' => TextAlign.left,
  'right' => TextAlign.right,
  _ => TextAlign.center,
};

/// `0xAARRGGBB` of a written colour. Null for an expression.
int? argbOf(String? written) => switch (huiParseHexColor(written)) {
  HuiColorParts(:final int a, :final int r, :final int g, :final int b) =>
    a << 24 | r << 16 | g << 8 | b,
  null => null,
};

/// The light that a document gives its displays, instead of the one there.
StageLight? lightOf(HuiIconStyle style) => style.blockLight == null
    ? null
    : StageLight(
        (style.skyLight ?? 0).toDouble(),
        style.blockLight!.toDouble(),
      );

/// The same size in all directions.
DisplayPose poseOf(double scale, {double turnZ = 0, double opacity = 1}) =>
    DisplayPose(
      scaleX: scale,
      scaleY: scale,
      scaleZ: scale,
      turnZ: turnZ,
      opacity: opacity,
    );

extension DisplayTurn on DisplayPose {
  /// `TextDisplayStyle.rotation`.
  Matrix4 get turn =>
      Matrix4.rotationX(turnX) *
      Matrix4.rotationY(turnY) *
      Matrix4.rotationZ(turnZ);
}

/// A text display of a document with the box that the plugin puts behind it.
/// The keys are [key] for the letters and `<key>/box-<n>`.
List<WorldText> textDisplay(
  String key, {
  required Vector3 place,
  required List<List<TextRun>> rows,
  required HuiIconStyle style,
  GlossHologramBox? box,
  DisplayPose? pose,
  double yaw = 0,
  double pitch = 0,
  double? range,
  Vector3? anchor,
  int order = 1,
  bool pressable = true,
}) {
  final DisplayPose shown = pose ?? _rest;
  final Matrix4 turn = shown.turn;
  final Matrix4 scale = Matrix4.scale(
    shown.scaleX * style.scaleX,
    shown.scaleY * style.scaleY,
    shown.scaleZ * style.scaleZ,
  );
  final Billboard billboard = billboardOf(style.billboard);
  final double ink = shown.opacity * style.textOpacity.clamp(0, 255) / 255;
  final StageLight? light = lightOf(style);
  final double reach = range ?? style.viewRange * clientViewRange;
  return <WorldText>[
    if (box != null && box.enabled)
      for (final (int at, BoxPart part) in boxParts(
        rows,
        style.lineWidth,
        box,
      ).indexed)
        WorldText(
          '$key/box-$at',
          place: place,
          rows: _space,
          billboard: billboard,
          yaw: yaw,
          pitch: pitch,
          transform: turn * scale * part.matrix,
          lineWidth: double.infinity,
          plate:
              ((part.colour >>> 24) * ink).round() << 24 |
              part.colour & 0xFFFFFF,
          seeThrough: style.seeThrough,
          range: reach,
          light: light,
          anchor: anchor ?? place,
          pressable: false,
        ),
    WorldText(
      key,
      place: place,
      rows: rows,
      billboard: billboard,
      yaw: yaw,
      pitch: pitch,
      transform: turn * scale,
      align: alignOf(style.textAlignment),
      lineWidth: style.lineWidth.clamp(1, 16384).toDouble(),
      plate: argbOf(style.backgroundArgb) ?? 0,
      shadow: style.shadow,
      seeThrough: style.seeThrough,
      opacity: ink,
      range: reach,
      light: light,
      anchor: anchor ?? place,
      order: order,
      pressable: pressable,
    ),
  ];
}

/// Blocks that a display with a view range of 1 is seen from: 64, times the
/// one and a half that a client with 12 chunks of view adds.
const double clientViewRange = 96;

const List<List<TextRun>> _space = <List<TextRun>>[
  <TextRun>[TextRun(' ')],
];

final DisplayPose _rest = DisplayPose();

/// One rectangle of a box: a text display with a single space, stretched.
final class BoxPart {
  const BoxPart(this.matrix, this.colour);

  final Matrix4 matrix;
  final int colour;
}

/// The background of a box and then the four sides of its border, from the
/// lower middle of the text.
List<BoxPart> boxParts(
  List<List<TextRun>> rows,
  int lineWidth,
  GlossHologramBox box,
) {
  final HologramBoxLayout layout = HologramBoxLayout.of(
    rows
        .map(
          (List<TextRun> row) => row
              .map((TextRun run) => '§${run.bold ? 'l' : 'r'}${run.text}')
              .join(),
        )
        .join('\n'),
    lineWidth: lineWidth,
    padding: box.padding.clamp(0, 64),
    border: box.borderWidth.clamp(0, 16),
  );
  final int back = argbOf(box.backgroundArgb) ?? 0;
  final int line = argbOf(box.borderArgb) ?? 0;
  BoxPart part(HologramBoxPart it, int colour) => BoxPart(
    Matrix4.translation(
          Vector3(
            (.5 + it.x - it.width / 10) * fontPixel,
            (layout.textHeight / 2 + it.y - it.height / 2) * fontPixel,
            _behind,
          ),
        ) *
        Matrix4.scale(it.width / 5, it.height / 10, 1),
    colour,
  );
  return <BoxPart>[
    if (back >>> 24 > 0) part(layout.panel, back),
    if (line >>> 24 > 0)
      for (final HologramBoxPart edge in layout.edges) part(edge, line),
  ];
}

const double _behind = -.002;

/// What a text of [rows] covers in blocks, on the middle of its lower edge and
/// without its box.
({double width, double height}) sizeOfRows(
  List<List<TextRun>> rows,
  GameFont font,
  HuiIconStyle style, {
  double scale = 1,
}) {
  final TextLayout layout = TextLayout.of(
    rows,
    font,
    lineWidth: style.lineWidth.toDouble(),
  );
  return (
    width: (layout.width + 1) * fontPixel * style.scaleX * scale,
    height: (layout.height + 1) * fontPixel * style.scaleY * scale,
  );
}
