import 'package:block_stage/block_stage.dart';

import '../host/app_files.dart';
import '../mc/assets/mc_model_resolver.dart';
import '../mc/assets/mc_model_store.dart';
import '../mc/assets/mc_pack_manifest.dart';
import '../state/notifier.dart';
import 'world_models.dart';

/// The blocks, items and mobs that the stages are made of, by the Minecraft
/// version they were read from (`tool/extract_minecraft_world_assets.dart`).
final String worldPackFolder = mcPackBaseUrl('26.4');

enum WorldPackState { idle, loading, ready, failed }

/// Loaded once per page, when the first stage asks for it.
abstract interface class WorldPack implements Listenable {
  WorldPackState get state;

  /// From 0 to 1, by the files that are in.
  double get progress;

  /// What there is to stand on a stage. [WorldModels.none] until it is
  /// [WorldPackState.ready].
  WorldModels get models;

  /// Which models there are. Null until it is [WorldPackState.ready].
  WorldPackIndex? get index;

  /// Starts it, or starts it again after a failure. Completes in both cases;
  /// [state] says how it ended.
  Future<void> load();
}

/// What the pack says in text. The textures belong to the host.
final class WorldPackIndex {
  const WorldPackIndex(this.manifest, this.models, this.font, this.particles);

  static Future<WorldPackIndex> read(AppFiles files) async {
    final McPackManifest manifest = McPackManifest.fromJson(
      await files.json('$worldPackFolder/pack.json') as Map<String, Object?>,
    );
    return WorldPackIndex(
      manifest,
      McModelResolver(
        McJsonModelStore.fromJson(
          await files.json('$worldPackFolder/${manifest.modelsPath}')
              as Map<String, Object?>,
        ),
      ),
      GameFont.fromJson(
        await files.json('$effects/font.json') as Map<String, Object?>,
      ),
      ParticleSheet.fromJson(
        await files.json('$effects/particles.json') as Map<String, Object?>,
      ),
    );
  }

  /// What the stage draws with itself: sky, water, letters, particles.
  static final String effects = '$worldPackFolder/effects';

  /// The names of the two atlases in [textures].
  static const String blocks = 'blocks', items = 'items';

  final McPackManifest manifest;
  final McModelResolver models;
  final GameFont font;
  final ParticleSheet particles;

  /// Every texture by the name a stage uses for it.
  Map<String, String> get textures => <String, String>{
    for (final MapEntry<String, String> texture in <String, String>{
      blocks: manifest.blocks.image,
      items: manifest.items.image,
      ...manifest.entityTextures,
      'player': manifest.player.skinPath,
      if (manifest.player.cape) 'player_cape': manifest.player.capePath,
    }.entries)
      texture.key: '$worldPackFolder/${texture.value}',
  };
}
