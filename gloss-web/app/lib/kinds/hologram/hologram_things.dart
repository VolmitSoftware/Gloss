import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/gloss_hologram_scene.dart';
import '../../logic/gloss_particle_preview.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_hologram.dart';
import '../../model/hui_icons.dart';
import '../../model/json_codec.dart';
import '../../property/json_path.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_creature.dart';
import '../../stage/world_icon.dart';
import '../../stage/world_meadow.dart';
import '../../stage/world_particles.dart';
import '../../stage/world_text.dart';
import '../scoreboard/game_text.dart';
import 'shown_hologram.dart';

/// What the server puts into the world for [doc] and the person of the sample,
/// at its height over the ground of the stage.
final class HologramPicture {
  HologramPicture._(this.doc, this.shown, this.now, this.key, this.anchor);

  factory HologramPicture.of(
    GlossHologramDoc doc,
    StageSituation now, {
    String key = 'hologram',
    String? look,
    String? page,
    String? turned,
    Vector3? anchor,
  }) {
    final ShownHologram shown = ShownHologram.of(
      doc,
      now.text,
      look: look,
      page: page,
      turned: turned,
    );
    return HologramPicture._(
      doc,
      shown,
      now,
      key,
      anchor ?? MeadowPlace.spawn + Vector3(0, heightOf(doc), 0),
    );
  }

  /// How far over the ground it hangs: as high as written, over the first
  /// whole block that leaves one free under its last line.
  static double heightOf(GlossHologramDoc doc) {
    final double y = doc.anchor.position[1];
    return y - (y - 1).floorToDouble();
  }

  final GlossHologramDoc doc;
  final ShownHologram shown;
  final StageSituation now;
  final String key;

  /// The middle of the lower edge.
  final Vector3 anchor;

  GlossHologramDoc get _doc => shown.doc;
  HuiIconStyle get style => _doc.style;

  late final List<HologramPreviewLine> lines = hologramPreviewLines(
    _doc,
    entityHeight: creatureHeight,
    entityWidth: creatureWidth,
  );

  /// The text as the server last sent it (`PersistentHologram.refreshTicks`).
  /// What animates goes with every tick, unless a pace of its own is written.
  late final GameText _text = now.text.every(
    _doc.refresh.contentTicks ??
        (lines.any(
              (HologramPreviewLine line) =>
                  line.isText &&
                  glossTextRequiresFastRefresh(
                    glossHologramLineText(line.source),
                  ),
            )
            ? 1
            : _doc.refreshTicks),
  );

  /// The one display with all lines of the usual size. Empty rows stand where
  /// another line has a display of its own.
  late final List<GlossLineRender> _joined = lines.isEmpty
      ? const <GlossLineRender>[]
      : glossDisplayLines(
          _text.line(
            <String>[
              for (final HologramPreviewLine line in lines)
                if (line.isText && !line.isScaledText)
                  glossHologramLineText(line.source)
                else
                  for (int row = 0; row < line.rows; row++) '',
            ].join('\n'),
            rich: true,
          ),
        );

  late final ParticleText _follows = ParticleText(
    particleTextOf(_joined),
    style,
  );

  double get _range => math.min(clientViewRange, _doc.viewDistance.toDouble());

  /// What a tick leaves out of the particles.
  String? get particleNoteLine =>
      particleNote(_doc.particleLayers, _follows.targets);

  late final List<StageThing> things = _things();

  List<StageThing> _things() {
    if (shown.isHidden ||
        lines.isEmpty ||
        now.distance > _doc.viewDistance ||
        now.tier == DistanceTier.culled) {
      return const <StageThing>[];
    }
    final bool full = now.tier == DistanceTier.full;
    return <StageThing>[
      ...textDisplay(
        key,
        place: anchor,
        rows: rowsOf(_joined),
        style: style,
        box: full ? _doc.box : null,
        yaw: _doc.yaw,
        pitch: _doc.pitch,
        range: _range,
      ),
      for (final (int index, HologramPreviewLine line) in lines.indexed)
        if (line.isScaledText)
          ..._scaled('$key/line-$index', line)
        else if (!line.isText && now.tier != DistanceTier.minimal)
          ?_object('$key/line-$index', line),
      ...particlesOf(
        key,
        now: now,
        layers: _doc.particleLayers,
        frame: frame,
        targets: _follows.targets,
      ),
    ];
  }

  double get shownYaw => _doc.yaw;
  double get shownPitch => _doc.pitch;

  late final ParticleFrame frame = displayFrame(
    anchor,
    billboard: billboardOf(style.billboard),
    eye: now.eye,
    yaw: _doc.yaw,
    pitch: _doc.pitch,
  );

  List<List<TextRun>> _rowsOf(HologramPreviewLine line) => rowsOf(
    glossDisplayLines(
      _text.line(glossHologramLineText(line.source), rich: true),
    ),
  );

  /// A line with a scale of its own: a display beside the big one, without a
  /// plate and just before it.
  List<WorldText> _scaled(String name, HologramPreviewLine line) => <WorldText>[
    WorldText(
      name,
      place: anchor,
      rows: _rowsOf(line),
      billboard: billboardOf(style.billboard),
      yaw: _doc.yaw,
      pitch: _doc.pitch,
      transform:
          Matrix4.translation(
            Vector3(0, line.centerY - line.height / 2, _depth),
          ) *
          Matrix4.scale(
            style.scaleX * line.scale,
            style.scaleY * line.scale,
            style.scaleZ * line.scale,
          ),
      align: alignOf(style.textAlignment),
      lineWidth: style.lineWidth.clamp(1, 16384).toDouble(),
      shadow: style.shadow,
      seeThrough: style.seeThrough,
      opacity: style.textOpacity.clamp(0, 255) / 255,
      range: _range,
      light: lightOf(style),
      anchor: anchor,
      order: 1,
    ),
  ];

  static const double _depth = .02;

  Figure? _object(String name, HologramPreviewLine line) {
    if (line.kind == 'entity') return _creature(name, line);
    final List<FigurePart> parts = switch (line.kind) {
      'block' => now.models.block(line.value),
      'head' => headParts(now.models),
      _ => now.models.item(itemOf(_iconOf(line), now)),
    };
    if (parts.isEmpty) return null;
    final Matrix4 at =
        Matrix4.translation(Vector3(0, line.centerY, _depth)) *
        Matrix4.scale(line.scale, line.scale, line.scale);
    return Figure(
      name,
      place:
          Matrix4.translation(anchor) *
          Matrix4.rotationY(-_doc.yaw) *
          Matrix4.rotationX(_doc.pitch),
      billboard: billboardOf(style.billboard),
      parts: now.memory.keep(name, (
        parts,
        line.centerY,
        line.scale,
      ), () => placedParts(parts, at)),
      range: _range,
      light: lightOf(style),
    );
  }

  /// Anything else than an icon is a barrier, as for the server.
  static HuiIcon? _iconOf(HologramPreviewLine line) {
    if (line.source case {'item': final Map<Object?, Object?> item}) {
      try {
        return HuiIcon.fromJson(huiReadObject(item, 'item'));
      } on HuiFormatException {
        // One that is still being typed.
      }
    }
    return null;
  }

  /// It stands upright whichever way the lines lean, looks at the viewer, and
  /// comes so far towards him that it does not cut through them
  /// (`HologramLineRenderer.rawPosition`).
  Figure? _creature(String name, HologramPreviewLine line) {
    final (:double width, :double height) = creatureSize(line.value);
    final double scale = line.scale.clamp(.0625, 16);
    final List<FigurePart> parts = creatureParts(line.value, now, scale: scale);
    if (parts.isEmpty) return null;
    final Vector3 up = Vector3(frame.up.x, frame.up.y, frame.up.z);
    final Vector3 normal = Vector3(frame.back.x, frame.back.y, frame.back.z);
    final Vector3 middle = anchor + up * line.centerY;
    final Vector3 toEye = now.eye.place - middle;
    final Vector3 ahead = Vector3(toEye.x, 0, toEye.z).normalized;
    final Vector3 right = Vector3(ahead.z, 0, -ahead.x);
    final double depth =
        scale /
            2 *
            (width * normal.dot(right).abs() +
                height * normal.y.abs() +
                width * normal.dot(ahead).abs()) +
        _depth;
    final double forward = -toEye.dot(normal);
    final Vector3 feet =
        middle +
        (forward > depth ? toEye * (depth / forward) : normal * -depth) -
        Vector3(0, height / 2 * scale, 0);
    return Figure(
      name,
      place: Matrix4.placed(
        feet,
        yaw: math.atan2(-toEye.x, toEye.z) * 180 / math.pi,
      ),
      parts: parts,
      range: _range,
    );
  }

  /// Everything it covers, for the camera.
  Bounds3 get bounds {
    double wide = 0, high = 0;
    for (final HologramPreviewLine line in lines) {
      high = math.max(high, line.centerY + line.height / 2);
      wide = math.max(wide, switch (line.kind) {
        'text' => sizeOfRows(
          _rowsOf(line),
          now.models.font,
          style,
          scale: line.scale,
        ).width,
        'entity' => creatureWidth(line.value) * line.scale,
        _ => line.scale,
      });
    }
    final double inset = hologramBoxInsetBlocks(_doc);
    final double half = math.max(.25, wide / 2 + inset);
    return Bounds3(
      anchor + Vector3(-half, -inset, -.1),
      anchor + Vector3(half, math.max(.25, high) + inset, .1),
    );
  }

  /// Whether the eye is before its lines. The client draws none from behind.
  bool get isFaced =>
      billboardOf(style.billboard) == Billboard.center ||
      (now.eye.place - anchor).dot(
            Vector3(frame.back.x, frame.back.y, frame.back.z),
          ) <
          0;

  /// Where the line of the document stands that was hit at [at] on the thing
  /// [hit].
  JsonPath? placeAt(String hit, Vector3 at) {
    if (hit.startsWith('$key/line-')) {
      final int? line = int.tryParse(hit.substring(key.length + 6));
      return line == null || line >= shown.lines.length
          ? null
          : shown.lines[line];
    }
    final double up = (at - anchor).dot(
      Vector3(frame.up.x, frame.up.y, frame.up.z),
    );
    double nearest = double.infinity;
    JsonPath? place;
    for (final (int index, HologramPreviewLine line) in lines.indexed) {
      final double off = (line.centerY - up).abs() - line.height / 2;
      if (off >= nearest || index >= shown.lines.length) continue;
      nearest = off;
      place = shown.lines[index];
    }
    return place;
  }

  bool get hasObjects => lines.any((HologramPreviewLine line) => !line.isText);

  /// What each line says, for a screen reader.
  String get words => lines.isEmpty
      ? huiText('Hologram')
      : _joined
            .map(plainGlossLine)
            .where((String it) => it.isNotEmpty)
            .join(' ');
}
