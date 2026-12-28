import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../logic/gloss_text.dart';
import '../logic/menu/menu_rules.dart' show menuImageMost;
import '../mc/assets/mc_display_pose.dart';
import '../mc/assets/mc_ids.dart';
import '../mc/rigs/mc_player_rig.dart';
import '../mc/rigs/mc_poses.dart' show McWalk;
import '../mc/rigs/mc_rigs.dart';
import '../model/gloss_hologram_box.dart';
import '../model/hui_icons.dart';
import '../services/image_library.dart';
import 'stage_situation.dart';
import 'world_models.dart';
import 'world_text.dart';

/// [parts] inside a figure at another place.
List<FigurePart> placedParts(List<FigurePart> parts, Matrix4 at) =>
    <FigurePart>[
      for (final FigurePart part in parts)
        FigurePart(
          part.name,
          mesh: part.mesh,
          texture: part.texture,
          matrix: at * part.matrix,
          tint: part.tint,
          surface: part.surface,
          shading: part.shading,
          glint: part.glint,
          bright: part.bright,
          outlined: part.outlined,
        ),
    ];

/// The picture at [address] as something flat that is seen from both sides,
/// its middle at the origin. The page loads it when it first meets it.
List<FigurePart> pictureParts(String address, double width, double height) =>
    <FigurePart>[
      FigurePart(
        address,
        mesh: _card,
        texture: address,
        matrix: Matrix4.scale(width, height, 1),
      ),
    ];

final Mesh _card = () {
  final MeshBuilder mesh = MeshBuilder(quads: 2);
  for (final double side in const <double>[1, -1]) {
    mesh.quad(
      <double>[
        -.5 * side, .5, 0, .5 * side, .5, 0, //
        .5 * side, -.5, 0, -.5 * side, -.5, 0,
      ],
      side > 0
          ? const <double>[0, 0, 1, 0, 1, 1, 0, 1]
          : const <double>[1, 0, 0, 0, 0, 1, 1, 1],
    );
  }
  return mesh.build();
}();

/// A creature on its feet at the origin, looking south. One without a model is
/// its picture of the catalog.
List<FigurePart> creatureParts(
  String type,
  StageSituation now, {
  double scale = 1,
  double headYaw = 0,
  double headPitch = 0,
  McWalk? walk,
}) {
  final String? rig = mcRigForEntityType(type);
  final List<FigurePart> body = rig == null
      ? const <FigurePart>[]
      : now.models.body(
          rig,
          age: now.tick,
          headYaw: headYaw,
          headPitch: headPitch,
          walk: walk,
        );
  if (body.isNotEmpty) {
    return scale == 1
        ? body
        : placedParts(body, Matrix4.scale(scale, scale, scale));
  }
  final String? picture = now.catalogs.entityTextureFor(type);
  return picture == null
      ? const <FigurePart>[]
      : placedParts(
          pictureParts(picture, scale, scale),
          Matrix4.translation(Vector3(0, scale / 2, 0)),
        );
}

/// The item that an icon asks for. An unknown one is a barrier, as the server
/// makes it.
String itemOf(HuiIcon? icon, StageSituation now) => switch (icon) {
  HuiItemIcon(:final String item) => item,
  HuiCustomItemIcon(:final String provider, :final String item) =>
    now.catalogs.customItems.entry(provider, item)?.material ?? 'barrier',
  _ => 'barrier',
};

/// The icon of a menu as it stands in the world: what `MenuIcon` and its kinds
/// put there. [place] is its middle, and it is turned like a display.
///
/// ```dart
/// ...iconThings('icon', marker.icon, place: above, yaw: 0, now: now),
/// ```
///
/// [rows] are the letters of a text that somebody has already read. Null for
/// [icon] is one that cannot be made: the checkerboard.
List<StageThing> iconThings(
  String key,
  HuiIcon? icon, {
  required Vector3 place,
  required StageSituation now,
  double yaw = 0,
  double pitch = 0,
  double roll = 0,
  double scale = 1,
  double? range,
  double opacity = 1,
  ImageLibrary? images,
  List<List<TextRun>>? rows,
  bool pressable = true,
}) {
  final HuiIconStyle style = icon?.style ?? HuiIconStyle();
  final double row = _row * style.scaleY;
  final Matrix4 turn =
      Matrix4.rotationY(-yaw) *
      Matrix4.rotationX(pitch) *
      Matrix4.rotationZ(roll);
  Vector3 at(double y) => place + turn.axisY * (y * scale);
  Figure figure(List<FigurePart> parts, double size, double lift) => Figure(
    key,
    place: Matrix4.translation(at(lift)) * turn,
    billboard: billboardOf(style.billboard),
    parts: placedParts(
      parts,
      Matrix4.scale(
        size * scale * style.scaleX,
        size * scale * style.scaleY,
        size * scale * style.scaleZ,
      ),
    ),
    glow: switch (argbOf(style.glowColor)) {
      null => null,
      final int argb => argb & 0xFFFFFF,
    },
    opacity: opacity,
    shadow: style.shadowRadius,
    shadowStrength: style.shadowStrength,
    range: range ?? style.viewRange * clientViewRange,
    light: lightOf(style),
    pressable: pressable,
  );
  List<WorldText> written(
    String key,
    double y,
    List<List<TextRun>> rows, {
    GlossHologramBox? box,
  }) => textDisplay(
    key,
    place: at(y),
    rows: rows,
    style: style,
    box: box,
    pose: poseOf(scale, turnZ: roll, opacity: opacity),
    yaw: yaw,
    pitch: pitch,
    range: range,
    anchor: place,
    pressable: pressable,
  );
  // Every line is a display of its own, and a box lies behind all of them.
  List<StageThing> lines(List<List<TextRun>> rows, [GlossHologramBox? box]) =>
      <StageThing>[
        if (box != null && box.enabled)
          ...written(
            key,
            -(rows.length * 10 / 2 * fontPixel + _textDrop * style.scaleY),
            rows,
            box: box,
          ).where((WorldText part) => part.key != key),
        for (final (int index, List<TextRun> line) in rows.indexed)
          ...written(
            rows.length == 1 ? key : '$key/$index',
            ((rows.length - 1) / 2 - index - 2) * row,
            <List<TextRun>>[line],
          ),
      ];
  List<StageThing> item(String id, int count) {
    final bool block = _drawsAsBlock(id, now.models);
    return <StageThing>[
      figure(
        now.models.item(
          id,
          pose: block ? McDisplayPose.none : McDisplayPose.gui,
        ),
        1,
        _lift + (count > 1 && !block ? _countLift : 0),
      ),
      if (count > 1)
        ...written(
          '$key/count',
          -row - .37,
          rowsOf(
            now.text.lines(
              '${icon?.extras['countFormat'] ?? '&f&l{count}'}'.replaceAll(
                '{count}',
                '$count',
              ),
            ),
          ),
        ),
    ];
  }

  switch (icon) {
    case null:
      return lines(_missing);
    case HuiTextIcon(:final String text, :final GlossHologramBox? box):
      return lines(rows ?? rowsOf(now.text.lines(text)), box);
    case HuiTextImageIcon(:final String path):
      return lines(_pixelsOf(path, images));
    case HuiAnimatedImageIcon(:final List<String> source, :final int speed):
      return source.isEmpty
          ? const <StageThing>[]
          : lines(_frameOf(source, speed, now.ms ~/ 50, images));
    case HuiItemIcon(:final int count) || HuiCustomItemIcon(:final int count):
      return item(itemOf(icon, now), count);
    case HuiBlockIcon(:final String block):
      return <StageThing>[figure(now.models.block(block), .75, _lift)];
    case HuiEntityIcon(:final String entity):
      // A real creature: it keeps its size and does not lean.
      return <StageThing>[
        Figure(
          key,
          place: Matrix4.placed(place, yaw: yaw),
          parts: creatureParts(entity, now),
          opacity: opacity,
          range: range,
          pressable: pressable,
        ),
      ];
    case HuiPlayerHeadIcon():
      return <StageThing>[
        figure(headParts(now.models, middle: -.25), 1, _lift),
      ];
  }
}

/// A player's head, [middle] blocks over the middle of the item it is.
List<FigurePart> headParts(WorldModels models, {double middle = 0}) =>
    placedParts(
      models.body(mcRigPlayerHead),
      Matrix4.translation(Vector3(0, middle - .25, 0)),
    );

/// Whether an icon changes with the time.
bool iconMoves(HuiIcon icon) => switch (icon) {
  HuiAnimatedImageIcon(:final List<String> source) => source.length > 1,
  HuiTextIcon(:final String text) => glossMenuTextNeedsRefresh(text),
  _ => false,
};

/// A row of a menu text, how far an item hangs under its place, and how far a
/// count lifts it.
const double _row = .21875, _lift = -.05, _countLift = .09;

/// How far the middle of a text hangs under its place
/// (`MenuIcon.textBoundingBoxCenter`).
const double _textDrop = .325;

/// `ItemMenuIcon.BLOCK_BLACKLIST`: blocks that a slot shows flat.
bool _drawsAsBlock(String id, WorldModels models) {
  final String name = mcItemId(id);
  return models.hasBlock(name) &&
      !const <String>{
        'barrier',
        'light',
        'hopper',
        'turtle_egg',
        'short_grass',
        'tall_grass',
        'glass_pane',
        'poppy',
        'dandelion',
      }.contains(name) &&
      !name.endsWith('_stained_glass_pane');
}

/// An image as the plugin writes it: a full block for each pixel, two spaces
/// for one that is not solid (`TextImageMenuIcon.createComponents`).
List<List<TextRun>> _pixelsOf(String path, ImageLibrary? images) {
  final StoredImage? stored = images?.byPath(path);
  if (stored == null ||
      stored.width > menuImageMost ||
      stored.height > menuImageMost) {
    return _missing;
  }
  final ImagePixels? pixels = images!.pixelsFor(path);
  // It is there and still being read.
  if (pixels == null) return const <List<TextRun>>[];
  return <List<TextRun>>[
    for (int y = 0; y < pixels.height; y++)
      <TextRun>[
        for (int x = 0; x < pixels.width; x++)
          if (pixels.at(x, y) >>> 24 == 0xFF)
            TextRun('█', colour: pixels.at(x, y))
          else
            ..._clear,
      ],
  ];
}

const List<TextRun> _clear = <TextRun>[TextRun(' ', bold: true), TextRun(' ')];

/// The picture of an animated image at [tick], with empty rows below it up to
/// the tallest one. One picture that cannot be drawn takes them all.
List<List<TextRun>> _frameOf(
  List<String> source,
  int speed,
  int tick,
  ImageLibrary? images,
) {
  final List<List<List<TextRun>>> frames = <List<List<TextRun>>>[
    for (final String path in source) _pixelsOf(path, images),
  ];
  if (frames.any((List<List<TextRun>> it) => identical(it, _missing))) {
    return _missing;
  }
  final int tallest = frames.fold(
    0,
    (int most, List<List<TextRun>> it) => math.max(most, it.length),
  );
  final int at = tick ~/ math.max(2, speed) % source.length;
  final int wide = images!.byPath(source[at])!.width;
  return <List<TextRun>>[
    ...frames[at],
    for (int row = frames[at].length; row < tallest; row++)
      <TextRun>[for (int x = 0; x < wide; x++) ..._clear],
  ];
}

/// `TextImageMenuIcon.MISSING`.
final List<List<TextRun>> _missing = () {
  const TextRun black = TextRun('████', colour: 0xFF000000);
  const TextRun pink = TextRun('████', colour: 0xFFF800F8);
  return <List<TextRun>>[
    for (int row = 0; row < 8; row++)
      row < 4 ? const <TextRun>[black, pink] : const <TextRun>[pink, black],
  ];
}();
