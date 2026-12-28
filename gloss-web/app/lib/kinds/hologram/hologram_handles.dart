import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/gloss_hologram_scene.dart';
import '../../model/vec3.dart';
import '../../property/json_path.dart';
import '../../stage/slots.dart' show StageCursor;
import '../../stage/stage_situation.dart';
import '../../stage/world_handles.dart';
import '../../stage/world_text.dart';
import 'hologram_boxes.dart';
import 'hologram_ground.dart';
import 'hologram_things.dart';

/// The numbers of a hologram that are dragged on it, while the look [look]
/// shows. [boxes] shows what takes its clicks as well.
WorldHandles hologramHandles(
  HologramPicture picture,
  HologramGround ground, {
  String? look,
  bool boxes = false,
}) {
  final StageSituation now = picture.now;
  final WorldHandles handles = WorldHandles.ofLook(
    now,
    picture.key,
    look,
    defaults: JsonPath.document,
  );
  final bool sized = handles.isOpen('hitbox');
  final HologramBoxes box = HologramBoxes(picture.doc);
  if (sized || boxes || handles.isOpen('actions')) {
    for (final (int row, Bounds3 one) in box.around(picture.anchor).indexed) {
      handles.line('click-$row', HologramBoxes.edgesOf(one));
    }
  }
  if (now.asPlayer) return handles;
  if (sized) _box(handles, box, picture.anchor);
  if (handles.isOpen('position') || handles.isTouched) {
    _place(handles, picture, ground);
  }
  if (handles.isOpen('turn') || handles.touches('hologram/turn')) {
    _turn(handles, picture);
  }
  if (handles.isOpen('display') || handles.touches('hologram/width')) {
    _width(handles, picture);
  }
  _scales(handles, picture);
  return handles;
}

/// The foot on the ground, and the height over it.
void _place(
  WorldHandles handles,
  HologramPicture picture,
  HologramGround ground,
) {
  const JsonPath path = JsonPath('anchor.position');
  final Vector3 at = picture.anchor;
  final Vector3 foot = Vector3(at.x, .03, at.z);
  void write(Vector3 next, bool fine) {
    final double step = fine ? .02 : .1;
    handles.write(path, <num>[
      for (final double number in ground.positionOf(next))
        WorldHandles.tidy(WorldHandles.stepped(number, step)),
    ]);
  }

  const double long = .3;
  handles.free(
    'foot',
    <Vector3>[
      foot - const Vector3(long, 0, 0),
      foot + const Vector3(long, 0, 0),
      foot - const Vector3(0, 0, long),
      foot + const Vector3(0, 0, long),
    ],
    onDrag: (Ray3 ray, bool shift) {
      final Vector3? to = WorldHandles.onLevel(ray, foot.y);
      if (to != null) write(Vector3(to.x, at.y, to.z), shift);
    },
  );
  handles.free(
    'height',
    <Vector3>[foot, at],
    cursor: StageCursor.resizeVertical,
    onDrag: (Ray3 ray, bool shift) {
      final double? up = WorldHandles.nearest(ray, foot, Vector3.up);
      if (up != null) {
        write(Vector3(at.x, math.max(0, foot.y + up), at.z), shift);
      }
    },
  );
}

/// The way it looks, as a hand on the ground, and how far it leans, as one
/// beside the lines. Only for the ways to turn that read them.
void _turn(WorldHandles handles, HologramPicture picture) {
  const double long = .9;
  final Vector3 at = picture.anchor;
  final Vector3 foot = Vector3(at.x, .03, at.z);
  final double yaw = picture.shownYaw, pitch = picture.shownPitch;
  final Billboard turns = billboardOf(picture.style.billboard);
  Vector3 ahead(double yaw) =>
      Matrix4.rotationY(-yaw).apply(const Vector3(0, 0, 1));
  if (turns == Billboard.fixed || turns == Billboard.horizontal) {
    handles.line('turn-ring', WorldHandles.ringAround(foot, long));
    handles.free(
      'turn-yaw',
      <Vector3>[foot, foot + ahead(yaw) * long],
      onDrag: (Ray3 ray, bool shift) {
        final Vector3? to = WorldHandles.onLevel(ray, foot.y);
        if (to == null || (to - foot).length < .05) {
          return;
        }
        handles.put(
          const JsonPath('yaw'),
          math.atan2(foot.x - to.x, to.z - foot.z) * 180 / math.pi,
          min: -180,
          max: 180,
          step: shift ? 1 : 5,
        );
      },
    );
  }
  if (turns == Billboard.fixed || turns == Billboard.vertical) {
    final Vector3 forward = turns == Billboard.fixed
        ? ahead(yaw)
        : ahead(180 + picture.now.eye.yaw);
    Vector3 tip(double pitch) {
      final double lean = pitch * math.pi / 180;
      return forward * (math.cos(lean) * long) -
          Vector3.up * (math.sin(lean) * long);
    }

    handles.free(
      'turn-pitch',
      <Vector3>[at, at + tip(pitch)],
      cursor: StageCursor.resizeVertical,
      onDrag: (Ray3 ray, bool shift) {
        final double? up = WorldHandles.nearest(
          ray,
          at + forward * long,
          Vector3.up,
        );
        if (up == null) return;
        handles.put(
          const JsonPath('pitch'),
          -math.atan2(up, long) * 180 / math.pi,
          min: -90,
          max: 90,
          step: shift ? 1 : 5,
        );
      },
    );
  }
}

Vector3 _of(Vec3 v) => Vector3(v.x, v.y, v.z);

/// Where a text wraps.
void _width(WorldHandles handles, HologramPicture picture) {
  if (!picture.lines.any((HologramPreviewLine line) => line.isText)) return;
  final double pixel = glossTextBlocksPerPixel * picture.style.scaleX;
  final Vector3 up = _of(picture.frame.up);
  final Vector3 way = _of(picture.frame.right) * (pixel / 2);
  final double tall = picture.lines.fold(
    .25,
    (double most, HologramPreviewLine line) =>
        math.max(most, line.centerY + line.height / 2),
  );
  final Vector3 edge =
      picture.anchor + way * picture.style.lineWidth.toDouble();
  handles.along(
    'width',
    path: const JsonPath('style.lineWidth'),
    from: picture.anchor,
    way: way,
    value: picture.style.lineWidth.toDouble(),
    min: 1,
    max: 16384,
    step: 5,
    cursor: StageCursor.resizeHorizontal,
    places: <Vector3>[edge, edge + up * tall],
  );
}

/// The size of the line that the pointer is on.
void _scales(WorldHandles handles, HologramPicture picture) {
  for (final (int index, HologramPreviewLine line) in picture.lines.indexed) {
    if (line.source is! Map || index >= picture.shown.lines.length) continue;
    if (!handles.touches('${picture.key}/line-$index') &&
        !handles.touches('${picture.key}/size-$index')) {
      continue;
    }
    handles.corner(
      'size-$index',
      path: picture.shown.lines[index].join(const JsonPath('scale')),
      middle: picture.anchor + _of(picture.frame.up) * line.centerY,
      reach: line.height / 2 / math.max(.01, line.scale),
      value: line.scale,
      min: .05,
      max: 16,
    );
  }
}

/// The sides of the box of a click.
void _box(WorldHandles handles, HologramBoxes box, Vector3 anchor) {
  final List<Bounds3> all = box.around(anchor);
  if (all.isEmpty) return;
  final Bounds3 first = all.first;
  final Vector3 right = Vector3(first.max.x, 0, first.max.z);
  handles
    ..along(
      'click-width',
      path: const JsonPath('hitbox.width'),
      from: Vector3(anchor.x, first.center.y, first.max.z),
      way: const Vector3(.5, 0, 0),
      value: box.width,
      min: .01,
      max: 64,
      cursor: StageCursor.resizeHorizontal,
      places: <Vector3>[
        right + Vector3(0, first.min.y, 0),
        right + Vector3(0, first.max.y, 0),
      ],
    )
    ..along(
      'click-height',
      path: const JsonPath('hitbox.height'),
      from: Vector3(anchor.x, anchor.y, first.max.z),
      // With a box for each line they all grow away from the middle.
      way: Vector3(0, all.length / 2, 0),
      value: box.height,
      min: .01,
      max: 64,
      cursor: StageCursor.resizeVertical,
      places: <Vector3>[
        Vector3(first.min.x, first.max.y, first.max.z),
        Vector3(first.max.x, first.max.y, first.max.z),
      ],
    );
}
