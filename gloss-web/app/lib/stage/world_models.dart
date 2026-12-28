import 'package:block_stage/block_stage.dart';

import '../mc/assets/mc_display_pose.dart';
import '../mc/assets/mc_ids.dart';
import '../mc/assets/mc_model_json.dart';
import '../mc/assets/mc_model_resolver.dart';
import '../mc/assets/mc_pack_manifest.dart';
import '../mc/assets/mc_tint.dart';
import '../mc/assets/mc_uv.dart';
import '../mc/mesh/block_quads.dart';
import '../mc/mesh/item_mesh.dart';
import '../mc/rigs/mc_container_rigs.dart';
import '../mc/rigs/mc_player_rig.dart';
import '../mc/rigs/mc_poses.dart';
import '../mc/rigs/mc_rig.dart';
import '../mc/rigs/mc_rigs.dart';
import 'world_icon.dart' show placedParts;
import 'world_meadow.dart';
import 'world_pack.dart';

/// Whose pixels an item is cut from.
typedef PixelsOf = McPixelSource Function(McAtlas atlas, McAtlasEntry entry);

/// The things of the pack as parts of a figure. Every mesh is made once and
/// handed out again, so it stays on the graphics card.
///
/// Before the pack is there every answer is empty, and [font] knows no letter.
final class WorldModels {
  WorldModels(WorldPackIndex this.index, this._pixels);

  WorldModels._none() : index = null, _pixels = null;

  static final WorldModels none = WorldModels._none();

  final WorldPackIndex? index;
  final PixelsOf? _pixels;

  late final GameFont font = index?.font ?? GameFont();
  ParticleSheet get particles => index?.particles ?? ParticleSheet.empty;

  /// The ground under every stage.
  late final Ground? meadow = switch (index) {
    final WorldPackIndex index => meadowOf(index),
    null => null,
  };

  final Map<String, List<FigurePart>> _items = <String, List<FigurePart>>{};
  final Map<String, List<FigurePart>> _blocks = <String, List<FigurePart>>{};
  final Map<String, McBody> _bodies = <String, McBody>{};

  /// An item as a display draws it, its middle at the origin. [pose] none is
  /// how menus and holograms show it, fixed is how a drop lies.
  List<FigurePart> item(String id, {McDisplayPose pose = McDisplayPose.none}) =>
      _items['$id ${pose.name}'] ??= _itemParts(id, pose);

  List<FigurePart> _itemParts(String id, McDisplayPose pose) {
    final WorldPackIndex? index = this.index;
    if (index == null) return const <FigurePart>[];
    final McItemModelResult found = index.models.resolveItem(mcItemId(id));
    if (found is! McItemModelResolved) return _containerItem(id, pose);
    final McResolvedModel model = found.model;
    final McTintLookup tint = mcTintLookup(found.tints);
    final bool items = mcUsesItemAtlas(model);
    final Mesh mesh = model.generated
        ? mcItemMesh(<McItemLayer>[
            for (final (int at, String texture) in model.layers.indexed)
              ?_layer(index, texture, tint(at)),
          ])
        : mcBlockMesh(
            mcBlockQuads(
              model,
              uv: items ? index.manifest.items.uv : index.manifest.blocks.uv,
              tint: tint,
            ),
          );
    return <FigurePart>[
      FigurePart(
        id,
        mesh: mesh,
        texture: items ? WorldPackIndex.items : WorldPackIndex.blocks,
        // The client turns an item in a display half way round.
        matrix:
            Matrix4.rotationY(180) *
            mcDisplayPoseMatrix(mcDisplayTransform(model, pose)),
        surface: _surfaceOf(model),
      ),
    ];
  }

  /// Chests and their like, which the client draws with their bodies.
  List<FigurePart> _containerItem(String id, McDisplayPose pose) {
    final List<FigurePart> body = _container(mcItemId(id), 0);
    if (body.isEmpty) return const <FigurePart>[];
    final McResolvedModel? base = index!.models.resolveModel(
      'item/${mcItemId(id)}',
    );
    return placedParts(
      body,
      Matrix4.rotationY(180) *
          mcDisplayPoseMatrix(
            base == null ? null : mcDisplayTransform(base, pose),
          ) *
          Matrix4.translation(const Vector3(0, -.5, 0)),
    );
  }

  McItemLayer? _layer(WorldPackIndex index, String texture, int colour) {
    // The pack keeps a copy of each `block/` layer with the items.
    final McAtlas atlas = index.manifest.items;
    final McAtlasEntry? entry = atlas.entries[texture];
    if (entry == null) return null;
    return McItemLayer(
      _pixels!(atlas, entry),
      atlas.uv(texture)!,
      colour: colour,
    );
  }

  /// A block display, its middle at the origin.
  List<FigurePart> block(String id) => _blocks[id] ??= _blockParts(id);

  List<FigurePart> _blockParts(String id) {
    final WorldPackIndex? index = this.index;
    final McResolvedModel? model = index?.models.resolveBlock(id);
    if (model == null || model.elements.isEmpty) return const <FigurePart>[];
    return <FigurePart>[
      FigurePart(
        id,
        mesh: mcBlockMesh(
          mcBlockQuads(
            model,
            uv: index!.manifest.blocks.uv,
            tint: (int? at) => mcTintForBlock(mcBlockId(id), at),
          ),
        ),
        texture: WorldPackIndex.blocks,
        matrix: Matrix4.identity(),
        surface: _surfaceOf(model),
      ),
    ];
  }

  /// Glass, ice and slime are drawn with what is behind them.
  static Surface _surfaceOf(McResolvedModel model) =>
      model.textures.values.any(
        (String texture) =>
            texture.endsWith('_stained_glass') ||
            texture.endsWith('_stained_glass_pane_top') ||
            const <String>{
              'block/tinted_glass',
              'block/ice',
              'block/frosted_ice_0',
              'block/slime_block',
              'block/honey_block_side',
              'block/nether_portal',
            }.contains(texture),
      )
      ? Surface.mixed
      : Surface.cut;

  McRig? rig(String id, {String? skin}) => mcRigById(
    id,
    slim: skin == null
        ? index?.manifest.player.slim ?? false
        : mcSkinIsSlim(skin),
  );

  /// A body on its feet at the origin, looking south: a creature, or a
  /// container by the id of its block, its lid up by [open]. Nothing for one
  /// that the pack does not have. A player with a [skin] wears one of the
  /// client, such as `slim/alex`, and no cape.
  List<FigurePart> body(
    String id, {
    double age = 0,
    double headYaw = 0,
    double headPitch = 0,
    bool sneaks = false,
    String? skin,
    double open = 0,
    McWalk? walk,
  }) {
    if (mcContainerOf(id) != null) return _container(id, open);
    final WorldPackIndex? index = this.index;
    final McRig? rig = this.rig(id, skin: skin);
    final String own = id == mcRigPlayerHead ? mcRigPlayer : id;
    if (index == null || rig == null || !index.textures.containsKey(own)) {
      return const <FigurePart>[];
    }
    final McRigPose pose = mcStandingPose(
      rig,
      age: age,
      headYaw: headYaw,
      headPitch: headPitch,
      sneaks: sneaks,
      walk: walk,
    );
    final McBody body = skin == null
        ? _bodyOf(rig)
        : _bodies['$id ${mcSkinIsSlim(skin)}'] ??= McBody(rig);
    final List<FigurePart> parts = body.parts(
      texture: skin == null ? own : '$worldPackFolder/${mcSkinSheet(skin)}',
      coat: id == 'sheep' ? 'sheep_wool' : null,
      pose: pose,
    );
    if (id != mcRigPlayer ||
        skin != null ||
        !index.textures.containsKey('player_cape')) {
      return parts;
    }
    return <FigurePart>[
      ...parts,
      ..._bodyOf(mcCapeRig).parts(
        texture: 'player_cape',
        pose: McRigPose(
          turns: <String, Vector3>{'cape': pose.turns['body'] ?? Vector3.zero},
          shifts: <String, Vector3>{
            'cape': pose.shifts['body'] ?? Vector3.zero,
          },
        ),
      ),
    ];
  }

  final Map<String, List<FigurePart>> _closed = <String, List<FigurePart>>{};

  List<FigurePart> _container(String id, double open) => open <= 0
      ? _closed[id] ??= _containerParts(id, 0)
      : _containerParts(id, open);

  List<FigurePart> _containerParts(String id, double open) {
    final McContainer? container = mcContainerOf(id);
    if (index == null || container == null) return const <FigurePart>[];
    return <FigurePart>[
      for (final (McRig rig, String sheet) in container.pieces)
        ..._bodyOf(rig).parts(
          texture: '$worldPackFolder/${mcContainerSheet(sheet)}',
          pose: mcLidPose(rig, open),
        ),
      if (container.carries case final String block)
        ...placedParts(
          _carried(block, open),
          Matrix4.translation(
                Vector3(0, .375 + .75 * (container.offset - 8) / 16, 0),
              ) *
              Matrix4.scale(.75, .75, .75),
        ),
    ];
  }

  /// The front of a block model looks north.
  List<FigurePart> _carried(String block, double open) =>
      mcContainerOf(block) != null
      ? _container(block, open)
      : placedParts(
          this.block(block),
          Matrix4.translation(const Vector3(0, .5, 0)) * Matrix4.rotationY(180),
        );

  McBody _bodyOf(McRig rig) => _bodies[rig.id] ??= McBody(rig);

  bool hasBlock(String id) =>
      index?.models.resolveBlock(id)?.elements.isNotEmpty ?? false;
}

/// How a display with [transform] shows an item, about its own middle: as big
/// as it is, then turned, then moved by sixteenths of a block. The client turns
/// about x, y and z in this order, other than it does with bodies.
Matrix4 mcDisplayPoseMatrix(McDisplayTransformJson? transform) {
  if (transform == null) return Matrix4.identity();
  final List<double> turn = transform.rotation;
  final List<double> move = transform.translation;
  final List<double> scale = transform.scale;
  return Matrix4.translation(
        Vector3(move[0] / 16, move[1] / 16, move[2] / 16),
      ) *
      Matrix4.rotationX(turn[0]) *
      Matrix4.rotationY(turn[1]) *
      Matrix4.rotationZ(turn[2]) *
      Matrix4.scale(scale[0], scale[1], scale[2]);
}
