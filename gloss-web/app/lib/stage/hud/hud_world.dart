import 'package:block_stage/block_stage.dart';

import '../world_controller.dart';
import '../world_meadow.dart' show MeadowPlace;
import '../world_models.dart';

/// The worlds behind a screen of the player that puts nothing into them. Nobody
/// walks there, so all stages share [meadow] and [somebody].
abstract final class HudWorld {
  static const Vector3 _eyes = Vector3(0, 1.62, 0);

  /// An empty meadow.
  static final WorldController meadow = _seenFrom(4);

  /// Somebody stands three blocks away and looks at the player.
  static final WorldController somebody = _somebody();

  /// A meadow for one stage, which gives it another sky and disposes it.
  static WorldController own() => _seenFrom(4);

  static WorldController _seenFrom(double blocks) =>
      WorldController(freeCamera: false)
        ..home = WorldHome(
          WorldHome.empty.bounds,
          away: blocks,
          look: MeadowPlace.spawn + _eyes,
        )
        ..asPlayer = true;

  static WorldController _somebody() {
    final WorldController world = _seenFrom(3);
    WorldModels? dressed;
    void dress() {
      if (identical(world.models, dressed)) return;
      dressed = world.models;
      world.show(<StageThing>[
        Figure(
          'somebody',
          place: Matrix4.placed(MeadowPlace.spawn),
          parts: world.models.body('player'),
          shadow: .5,
          pressable: false,
        ),
      ]);
    }

    world.addListener(dress);
    dress();
    return world;
  }
}
