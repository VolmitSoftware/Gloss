import 'package:block_stage/block_stage.dart';

import '../../logic/cards/card_particles.dart';
import '../../logic/cards/card_place.dart';
import '../../logic/gloss_particle_preview.dart';
import '../../logic/mc_text.dart';
import '../../logic/preview_card_scene.dart';
import '../../logic/preview_sim.dart';
import '../../mc/assets/mc_display_pose.dart';
import '../../model/hui_icons.dart';
import '../../model/particle_layer.dart';
import '../../model/vec3.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_icon.dart';
import '../../stage/world_particles.dart';
import '../../stage/world_text.dart';

/// The key of the slot that a [CardItem] of the list `items` draws.
String cardSlotKey(String key, int index) => '$key/slot-$index';

/// The displays of a card that hangs at [place], from `ContainerPreview`.
List<StageThing> cardThings(
  PreviewCardScene scene,
  CardPlace place,
  StageSituation now, {
  String key = 'card',
}) {
  final List<(int, CardItem)> layers = scene.items.indexed.toList()
    ..sort(((int, CardItem) a, (int, CardItem) b) {
      final int deeper = a.$2.z.compareTo(b.$2.z);
      return deeper != 0 ? deeper : a.$1.compareTo(b.$1);
    });
  final _Displays out = _Displays(key, place, now);
  for (final (int index, CardItem item) in layers) {
    switch (item) {
      case CardPanel():
        out.plate('$index', item, item.width, item.height, item.color);
      case CardCell():
        out.plate('$index', item, item.size, item.size, item.color);
      case CardSlot():
        out.slot(index, item);
      case CardLabel():
        out.label('$index', item);
    }
  }
  return <StageThing>[
    ...out.things,
    ...particlesOf(
      key,
      now: now,
      layers: scene.particleLayers,
      frame: _frameOf(place),
      targets: (GlossParticleLayer layer) =>
          cardParticleTargets(scene, layer, pixel: place.pixel),
    ),
  ];
}

ParticleFrame _frameOf(CardPlace place) => ParticleFrame(
  origin: _vec(place.anchor),
  right: _vec(place.right),
  up: _vec(place.up),
  back: _vec(place.away),
);

Vec3 _vec(Vector3 v) => Vec3(v.x, v.y, v.z);

final class _Displays {
  _Displays(this.key, this.place, this.now);

  final String key;
  final CardPlace place;
  final StageSituation now;
  final List<StageThing> things = <StageThing>[];

  static final HuiIconStyle _plain = HuiIconStyle();

  static const List<List<TextRun>> _space = <List<TextRun>>[
    <TextRun>[TextRun(' ')],
  ];

  /// A single space with a coloured background, stretched to [width] by
  /// [height] pixels.
  void plate(String name, CardItem item, int width, int height, int colour) =>
      _plate(name, item, item.style ?? _plain, width, height, colour);

  void _plate(
    String name,
    CardItem item,
    HuiIconStyle style,
    int width,
    int height,
    int colour, {
    bool pressable = false,
  }) {
    if (colour >>> 24 == 0 && !pressable) return;
    final double scale = place.text(item.z);
    _text(
      name,
      place.at(item.x, item.y, item.z),
      _space,
      style,
      width: width / 5 * scale * style.scaleX,
      height: height / 10 * scale * style.scaleY,
      right: .5,
      down: 5,
      plate: colour,
      billboard: Billboard.fixed,
      pressable: pressable,
    );
  }

  void label(String name, CardLabel item) {
    final HuiIconStyle style = item.style ?? _plain;
    final double scale = place.text(item.z);
    final List<List<TextRun>> rows = _rowsOf(item.text);
    if (item.box case final box? when box.enabled) {
      for (final (int at, BoxPart part) in boxParts(
        rows,
        style.lineWidth,
        box,
      ).indexed) {
        _text(
          '$name/box-$at',
          place.at(item.x, item.y, item.z),
          _space,
          style,
          width: scale * style.scaleX,
          height: scale * style.scaleY,
          right: 1,
          down: 4.5,
          inside: part.matrix,
          plate:
              ((part.colour >>> 24) * _inkOf(style)).round() << 24 |
              part.colour & 0xFFFFFF,
        );
      }
    }
    _text(
      name,
      place.at(item.x, item.y, item.z),
      rows,
      style,
      width: scale * style.scaleX,
      height: scale * style.scaleY,
      right: 1,
      down: 4.5,
      plate: item.background,
    );
  }

  void slot(int index, CardSlot slot) {
    final HuiIconStyle well = slot.wellStyle ?? _plain;
    _plate(
      '$index',
      slot,
      well,
      slot.size,
      slot.size,
      slot.wellColor,
      pressable: true,
    );
    final SimSlotItem? item = slot.item;
    if (item == null || item.isEmpty) return;
    final HuiIconStyle style = slot.style ?? _plain;
    final double size = 15 * place.pixel * place.shrink(slot.z + 1.5);
    things.add(
      Figure(
        cardSlotKey(key, index),
        place: _facing(place.at(slot.x, slot.y, slot.z + 1.5)),
        parts: placedParts(
          _pictured(item.material),
          Matrix4.scale(
            size * style.scaleX,
            size * style.scaleY,
            size * style.scaleZ,
          ),
        ),
        light: slot.style == null ? StageLight.full : lightOf(style),
        pressable: false,
      ),
    );
    if (item.count <= 1) return;
    final double scale = place.text(slot.z + 3);
    _text(
      '$index/count',
      place.at(
        slot.x + slot.size / 2 - 4,
        slot.y - slot.size / 2 + 4.5,
        slot.z + 3,
      ),
      <List<TextRun>>[
        <TextRun>[TextRun('${item.count}', bold: true)],
      ],
      well,
      width: scale * well.scaleX,
      height: scale * well.scaleY,
      right: 1,
      down: 4.5,
      plate: argbOf(well.backgroundArgb) ?? 0,
    );
  }

  static double _inkOf(HuiIconStyle style) =>
      style.textOpacity.clamp(0, 255) / 255;

  static List<List<TextRun>> _rowsOf(List<McSpan> spans) {
    final List<List<TextRun>> rows = <List<TextRun>>[<TextRun>[]];
    for (final McSpan span in spans) {
      for (final (int at, String text) in span.text.split('\n').indexed) {
        if (at > 0) rows.add(<TextRun>[]);
        if (text.isEmpty) continue;
        rows.last.add(
          TextRun(
            text,
            colour: 0xFF000000 | span.color,
            bold: span.bold,
            italic: span.italic,
            underlined: span.underlined,
            struck: span.strikethrough,
            obfuscated: span.obfuscated,
          ),
        );
      }
    }
    return rows;
  }

  /// The model in the pose of an item frame, or the picture of the catalog.
  List<FigurePart> _pictured(String id) {
    final List<FigurePart> model = now.models.item(
      id,
      pose: McDisplayPose.fixed,
    );
    if (model.isNotEmpty) return model;
    final String? picture = now.catalogs.textureFor(id);
    return picture == null
        ? now.models.item('barrier', pose: McDisplayPose.fixed)
        : pictureParts(picture, 1, 1);
  }

  Matrix4 _facing(Vector3 at) =>
      Matrix4.placed(at, yaw: place.yaw) * Matrix4.rotationX(place.pitch);

  /// [width] and [height] are the scale of the display; [right] and [down]
  /// what the server moves it by, in pixels of its font.
  void _text(
    String name,
    Vector3 at,
    List<List<TextRun>> rows,
    HuiIconStyle style, {
    required double width,
    required double height,
    required double right,
    required double down,
    required int plate,
    Matrix4? inside,
    Billboard? billboard,
    bool pressable = false,
  }) {
    final Matrix4 shape =
        Matrix4.translation(
          Vector3(-right * width * fontPixel, -down * height * fontPixel, 0),
        ) *
        Matrix4.scale(width, height, style.scaleZ);
    things.add(
      WorldText(
        '$key/$name',
        place: at,
        rows: rows,
        billboard: billboard ?? billboardOf(style.billboard),
        yaw: place.yaw,
        pitch: place.pitch,
        transform: inside == null ? shape : shape * inside,
        align: alignOf(style.textAlignment),
        lineWidth: inside != null || identical(rows, _space)
            ? double.infinity
            : style.lineWidth.clamp(1, 16384).toDouble(),
        plate: plate,
        shadow: style.shadow,
        seeThrough: style.seeThrough,
        opacity: inside != null || identical(rows, _space) ? 1 : _inkOf(style),
        light: lightOf(style),
        anchor: place.anchor,
        order: things.length,
        pressable: pressable,
      ),
    );
  }
}
