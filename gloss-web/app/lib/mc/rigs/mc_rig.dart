/// Bodies as the client builds them: parts that turn about a joint, and boxes
/// in pixels of the model.
///
/// In the space of the model y goes down, the front looks to -z and the feet
/// stand at y 24. [McBody] turns that round. Blocks are upright in theirs.
library;

import 'package:block_stage/block_stage.dart';

final class McBox {
  const McBox(
    this.from,
    this.size,
    this.u,
    this.v, {
    this.mirror = false,
    this.grow = 0,
  });

  /// Lowest corner, from the joint of the part.
  final Vector3 from;
  final Vector3 size;

  /// Left top of the unfolded box in the texture: top and bottom above, then
  /// right, front, left and back in a row.
  final int u;
  final int v;

  /// Reflected left to right, as the client does with the left limbs of mobs.
  final bool mirror;

  /// Pixels the box is larger on every side.
  final double grow;
}

final class McRigPart {
  const McRigPart(
    this.name,
    this.joint,
    this.boxes, {
    this.lean = Vector3.zero,
    this.coat = false,
  });

  final String name;
  final Vector3 joint;
  final List<McBox> boxes;

  /// Degrees at rest.
  final Vector3 lean;

  /// Drawn with the second texture: the wool of a sheep.
  final bool coat;
}

final class McRig {
  const McRig({
    required this.id,
    required this.textureHeight,
    required this.parts,
    required this.heightBlocks,
    required this.eyeHeightBlocks,
    this.widthBlocks = 0.6,
    this.shadow = 0.5,
    this.scale = 1,
    this.textureWidth = 64,
    this.upright = false,
    this.turn = 0,
  });

  final String id;
  final int textureWidth;
  final int textureHeight;
  final List<McRigPart> parts;

  /// How the client scales the whole model, 0.9375 for the player.
  final double scale;

  /// Built as the block of a renderer: from 0 to 16, y upwards, the front to z.
  final bool upright;

  /// Degrees that bring its front to the south.
  final double turn;

  /// The box others hit.
  final double heightBlocks;
  final double widthBlocks;
  final double eyeHeightBlocks;

  /// Radius of the round shadow in blocks.
  final double shadow;

  Iterable<McRigPart> partsNamed(String name) =>
      parts.where((McRigPart part) => part.name == name);
}

/// Degrees and pixels on top of a body at rest, by the name of a part.
final class McRigPose {
  const McRigPose({
    this.turns = const <String, Vector3>{},
    this.shifts = const <String, Vector3>{},
  });

  static const McRigPose rest = McRigPose();

  final Map<String, Vector3> turns;
  final Map<String, Vector3> shifts;
}

/// The meshes of a rig. Make one per rig and keep it.
final class McBody {
  McBody(this.rig)
    : _limbs = <_Limb>[
        for (final McRigPart part in rig.parts) ...<_Limb>[
          for (final bool layer in <bool>[false, true])
            if (part.boxes.any((McBox box) => (box.grow > 0) == layer))
              _Limb(
                part,
                _meshOf(
                  part.boxes.where((McBox box) => (box.grow > 0) == layer),
                  rig,
                ),
                layer: layer,
              ),
        ],
      ];

  final McRig rig;
  final List<_Limb> _limbs;

  /// Stands on its feet at the origin and looks south.
  List<FigurePart> parts({
    required String texture,
    String? coat,
    McRigPose pose = McRigPose.rest,
    int tint = 0xFFFFFFFF,
  }) {
    final Matrix4 size = Matrix4.scale(rig.scale, rig.scale, rig.scale);
    final Matrix4 whole = rig.turn == 0
        ? size
        : Matrix4.rotationY(rig.turn) * size;
    return <FigurePart>[
      for (final _Limb limb in _limbs)
        if (!limb.part.coat || coat != null)
          FigurePart(
            limb.part.name,
            mesh: limb.mesh,
            texture: limb.part.coat ? coat! : texture,
            surface: limb.layer && !limb.part.coat
                ? Surface.mixed
                : Surface.cut,
            tint: tint,
            matrix: whole * _placeOf(limb.part, pose, upright: rig.upright),
          ),
    ];
  }
}

final class _Limb {
  const _Limb(this.part, this.mesh, {required this.layer});

  final McRigPart part;
  final Mesh mesh;

  /// Clothes over the skin, which can be half see-through.
  final bool layer;
}

Matrix4 _placeOf(McRigPart part, McRigPose pose, {required bool upright}) {
  final Vector3 joint = part.joint + (pose.shifts[part.name] ?? Vector3.zero);
  final Vector3 turn = part.lean + (pose.turns[part.name] ?? Vector3.zero);
  if (upright) {
    return Matrix4.translation(
          Vector3((joint.x - 8) / 16, joint.y / 16, (joint.z - 8) / 16),
        ) *
        Matrix4.rotationZ(turn.z) *
        Matrix4.rotationY(turn.y) *
        // The mesh is turned round already.
        Matrix4.rotationX(turn.x + 180);
  }
  return Matrix4.translation(
        Vector3(joint.x / 16, (24 - joint.y) / 16, -joint.z / 16),
      ) *
      Matrix4.rotationZ(-turn.z) *
      Matrix4.rotationY(-turn.y) *
      Matrix4.rotationX(turn.x);
}

Mesh _meshOf(Iterable<McBox> boxes, McRig rig) {
  final MeshBuilder builder = MeshBuilder(quads: boxes.length * 6);
  for (final McBox box in boxes) {
    _addBox(builder, box, rig);
  }
  return builder.build();
}

/// The unfolding of the client's `ModelPart.Cube`, seen from outside: the
/// first rectangle of a side belongs to the body's own right.
void _addBox(MeshBuilder builder, McBox box, McRig rig) {
  final double grow = box.grow;
  double x0 = (box.from.x - grow) / 16;
  double x1 = (box.from.x + box.size.x + grow) / 16;
  if (box.mirror) (x0, x1) = (x1, x0);
  final double top = -(box.from.y - grow) / 16;
  final double foot = -(box.from.y + box.size.y + grow) / 16;
  final double front = -(box.from.z - grow) / 16;
  final double back = -(box.from.z + box.size.z + grow) / 16;
  final double w = box.size.x, h = box.size.y, d = box.size.z;
  final double u = box.u.toDouble(), v = box.v.toDouble();

  void side(
    List<double> corners,
    double left,
    double upper,
    double right,
    double lower,
  ) {
    final double l = left / rig.textureWidth, r = right / rig.textureWidth;
    final double t = upper / rig.textureHeight, b = lower / rig.textureHeight;
    final List<double> uvs = <double>[l, t, r, t, r, b, l, b];
    // A reflected box would show its insides.
    builder.quad(
      box.mirror ? _backwards(corners, 3) : corners,
      box.mirror ? _backwards(uvs, 2) : uvs,
    );
  }

  side(
    <double>[x0, top, back, x1, top, back, x1, top, front, x0, top, front],
    u + d,
    v,
    u + d + w,
    v + d,
  );
  // The client reads the underside from back to front.
  side(
    <double>[x0, foot, front, x1, foot, front, x1, foot, back, x0, foot, back],
    u + d + w,
    v + d,
    u + d + 2 * w,
    v,
  );
  side(
    <double>[x0, top, back, x0, top, front, x0, foot, front, x0, foot, back],
    u,
    v + d,
    u + d,
    v + d + h,
  );
  side(
    <double>[x0, top, front, x1, top, front, x1, foot, front, x0, foot, front],
    u + d,
    v + d,
    u + d + w,
    v + d + h,
  );
  side(
    <double>[x1, top, front, x1, top, back, x1, foot, back, x1, foot, front],
    u + d + w,
    v + d,
    u + 2 * d + w,
    v + d + h,
  );
  side(
    <double>[x1, top, back, x0, top, back, x0, foot, back, x1, foot, back],
    u + 2 * d + w,
    v + d,
    u + 2 * d + 2 * w,
    v + d + h,
  );
}

List<double> _backwards(List<double> values, int each) => <double>[
  for (int i = values.length - each; i >= 0; i -= each)
    ...values.getRange(i, i + each),
];
