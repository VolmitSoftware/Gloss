import 'package:block_stage/block_stage.dart' show Eye, Ray3, Vector3;

import '../kinds/scoreboard/game_text.dart';
import '../l10n/hui_localizations.dart';
import '../logic/number_value.dart';
import '../logic/world/distance_tier.dart';
import '../property/json_path.dart';
import '../property/part_tree.dart';
import '../property/property_context.dart';
import '../session/document_view.dart';
import '../services/catalogs.dart';
import 'sample.dart';
import 'world_grip.dart';
import 'world_models.dart';

export '../logic/world/distance_tier.dart';

/// The moment and the viewer that the things of a kind are made for.
final class StageSituation {
  StageSituation(
    this.part, {
    required this.ms,
    required this.tick,
    required this.eye,
    required this.models,
    required this.memory,
    this.seed = 1,
    this.distance = 0,
    this.plays = false,
    this.asPlayer = false,
    this.fromBehind = false,
    this.boxes = false,
    this.aim,
    this.over,
    this.stands,
    this.values = const <String, Object>{},
  });

  /// The document, and what of it is open in the dock.
  final PropertyContext part;

  /// The clock of the server in milliseconds, for texts.
  final int ms;

  /// Ticks since the start of the run, for everything else.
  final double tick;

  /// Decides everything that is random.
  final int seed;
  final Eye eye;
  final WorldModels models;
  final StageMemory memory;

  /// Blocks between the viewer and the thing.
  final double distance;

  /// Whether the clock runs.
  final bool plays;

  /// Whether it is the view from the eyes of a player who walks.
  final bool asPlayer;

  /// Whether the player in the picture is the one of the sample, whom the
  /// camera sees from behind.
  final bool fromBehind;

  /// Whether the boxes that take presses are drawn.
  final bool boxes;

  /// Where the viewer looks: through the pointer, or through the middle of the
  /// picture in the view from his eyes. Null while the pointer is away.
  final Ray3? aim;

  /// The key of the thing, or of the handle, that the pointer is on.
  final String? over;

  /// The eyes of the player in a world that he walks through while the camera
  /// is elsewhere. Null on a stage that shows one thing.
  final Vector3? stands;

  /// What some variables are for the one that it is about, in place of the
  /// sample.
  final Map<String, Object> values;

  /// What is dragged beside the grips of the [WorldShot], by the key of its
  /// thing: for things that several kinds have, as the layers of particles.
  final Map<String, WorldGrip> grips = <String, WorldGrip>{};

  /// Says why nothing is there, with [limit] the last distance of the document.
  String? gone(double limit) => distance > limit
      ? huiText('Hidden beyond {blocks} blocks', <String, Object?>{
          'blocks': formatNumber(limit),
        })
      : tier == DistanceTier.culled
      ? huiText('Nothing is sent beyond {blocks} blocks', <String, Object?>{
          'blocks': formatNumber(DistanceTier.culledBeyond),
        })
      : null;

  /// The particle layer that is open in Properties: a part of its own, or an
  /// entry on the page of the open part.
  late final ({JsonPath root, String id})? openLayer = _openLayer();

  ({JsonPath root, String id})? _openLayer() {
    final bool isPart = part.part.group == 'particles';
    final Iterable<JsonPath> entries = isPart
        ? const <JsonPath>[]
        : part.session.ui
              .openEntries(part.workspace.workspace.activeId)
              .where(
                (JsonPath place) => place.parent?.last == 'particleLayers',
              );
    if (!isPart && entries.isEmpty) return null;
    final PartTree? parts = part.session.parts;
    final JsonPath? root = isPart
        ? parts?.find(part.part)?.context.root
        : entries
              .where((JsonPath place) => parts?.partAt(place).ref == part.part)
              .firstOrNull;
    return switch (root) {
      final JsonPath root when part.document.read(root.key('id')) is String => (
        root: root,
        id: part.document.read(root.key('id'))! as String,
      ),
      _ => null,
    };
  }

  DistanceTier get tier => DistanceTier.of(distance);

  /// The person of the sample.
  Sample get viewer => part.session.sample;
  HuiCatalogs get catalogs => part.session.catalogs;

  late final GameText text = GameText(part, ms, values: values);

  /// Shows the row of the value at [place] of the document in Properties: what
  /// a press on something in the picture does while nobody plays.
  void openRow(JsonPath place) => part.session.ui.openPart(
    part.session.parts?.partAt(place).ref ?? part.part,
    reveal: place,
  );
}

/// What the things of a stage keep from one moment to the next, so that the
/// painter meets the same objects again.
final class StageMemory {
  final Map<String, (Object?, Object)> _kept = <String, (Object?, Object)>{};

  /// What [make] made for [key], made anew when [from] is another one.
  T keep<T extends Object>(String key, Object? from, T Function() make) {
    final (Object?, Object)? known = _kept[key];
    if (known != null && known.$1 == from) return known.$2 as T;
    final T made = make();
    _kept[key] = (from, made);
    return made;
  }

  void clear() => _kept.clear();
}
