/// Tints, with no biome to read: the client's values for the plains.
///
/// Potion, map and dye colours depend on the item stack, which nobody here
/// has; they stay white, as an untinted face.
library;

import 'mc_model_json.dart';
import 'mc_uv.dart';

const int mcTintNone = 0xFFFFFFFF;
const int mcTintGrass = 0xFF91BD59;
const int mcTintFoliage = 0xFF77AB2F;
const int mcTintDryFoliage = 0xFFBFB755;
const int mcTintWater = 0xFF3F76E4;

/// The tint for a face's `tintindex` against an item definition's `tints`.
int mcTintFor(List<McTintJson> tints, int? tintIndex) {
  if (tintIndex == null || tintIndex < 0 || tintIndex >= tints.length) {
    return mcTintNone;
  }
  final McTintJson tint = tints[tintIndex];
  final int? written = tint.defaultArgb;
  return switch (tint.type) {
    'grass' => mcTintGrass,
    'foliage' => mcTintFoliage,
    'dry_foliage' => mcTintDryFoliage,
    'water' => mcTintWater,
    _ => written == null ? mcTintNone : 0xFF000000 | (written & 0xFFFFFF),
  };
}

McTintLookup mcTintLookup(List<McTintJson> tints) =>
    (int? index) => mcTintFor(tints, index);

/// Blocks of the world have no item definition; their name decides.
int mcTintForBlock(String blockId, int? tintIndex) {
  if (tintIndex == null) return mcTintNone;
  if (blockId == 'water' || blockId.endsWith('_water')) return mcTintWater;
  if (blockId.endsWith('_leaves') || blockId == 'vine') return mcTintFoliage;
  return switch (blockId) {
    'grass_block' ||
    'short_grass' ||
    'tall_grass' ||
    'fern' ||
    'large_fern' ||
    'sugar_cane' => mcTintGrass,
    _ => mcTintNone,
  };
}
