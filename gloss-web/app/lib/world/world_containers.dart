import 'package:block_stage/block_stage.dart' show Vector3;

import '../kinds/container_preview/card_run.dart';
import '../kinds/container_preview/container_things.dart' show ContainerPlace;
import '../kinds/container_preview/workspace_cards.dart';
import '../logic/preview_sim_controls.dart';
import '../model/preview_doc.dart';
import '../state/document_reading.dart';
import '../state/editor_store.dart';
import 'world_documents.dart';
import 'world_places.dart';
import 'world_sight.dart' show WorldSight;

/// A block with a card over it.
final class WorldContainer {
  WorldContainer._(this.id, this.sim) : key = 'container-$id';

  /// Of the document of its card.
  final String id;
  final String key;
  final PreviewSimController sim;
  late final CardRun run = CardRun(sim, key: key);
  late ContainerPlace place;
}

/// The containers in the meadow: one for every card, as far as a player can get
/// that card at all.
final class WorldContainers {
  final Map<String, WorldContainer> _kept = <String, WorldContainer>{};

  /// By the id of the document.
  final Map<String, WorldContainer> standing = <String, WorldContainer>{};

  /// The name of the card that takes the container of another one, by the id of
  /// the one that loses.
  final Map<String, String> beaten = <String, String>{};

  /// Blocks ahead and to the right, in the order the containers come. The first
  /// one is near, the others stand in a row behind what hangs in the middle.
  static const List<(double, double)> _spots = <(double, double)>[
    (6, 1), (11, -1.4), (11, -3.2), (11, -5), //
    (11, 6.5), (11, -6.8), (11, 8.3), (11, -8.6), //
  ];

  /// The chest is the one everybody tries, so it comes first.
  static List<DocumentReading> _chestFirst(WorldDocuments documents) {
    final List<DocumentReading> chests = <DocumentReading>[],
        others = <DocumentReading>[];
    for (final DocumentReading reading
        in documents.readingsOf<HuiPreviewDoc>()) {
      final HuiPreviewDoc card = reading.model! as HuiPreviewDoc;
      final bool isChest = card.match.blocks.any(
        (String it) => it.split(':').last.toLowerCase() == 'chest',
      );
      (isChest ? chests : others).add(reading);
    }
    return <DocumentReading>[...chests, ...others];
  }

  /// Puts one block for each card into [places]. What lies in a container that
  /// was there before stays in it.
  void lay(WorldDocuments documents, WorldPlaces places) {
    standing.clear();
    beaten.clear();
    final WorkspaceCards cards = WorkspaceCards.of(documents.store.workspace);
    for (final DocumentReading reading in _chestFirst(documents)) {
      final HuiPreviewDoc card = reading.model! as HuiPreviewDoc;
      if (card.match.special == 'locked') continue;
      final WorldContainer container = _kept[reading.id] ??= WorldContainer._(
        reading.id,
        PreviewSimController(),
      );
      container.sim.sync(
        card,
        documents.revision,
        documents.store.catalogs.previewLang,
      );
      final String name = container.sim.sim.blockType;
      if (name.isEmpty) continue;
      final bool isEntity = container.sim.sim.isEntity;
      final String? wins = cards.chosen(
        ContainerPlace(name, Vector3.zero, isEntity: isEntity),
      );
      if (wins != null && wins != reading.runtimeId) {
        beaten[reading.id] = wins;
        continue;
      }
      final int at = standing.length;
      if (at >= WorldSight.mostContainers) continue;
      final (double ahead, double right) = _spots[at % _spots.length];
      final Vector3 spot = places.spot(ahead, right, clear: 1.5);
      container.place = ContainerPlace(
        name,
        Vector3(spot.x.floor() + .5, 0, spot.z.floor() + .5),
        isEntity: isEntity,
      );
      standing[reading.id] = container;
    }
  }

  /// Takes the cards as they are now, without moving a block.
  void follow(WorldDocuments documents) {
    for (final WorldContainer container in standing.values) {
      if (documents.byId(container.id)?.model case final HuiPreviewDoc card) {
        container.sim.sync(
          card,
          documents.revision,
          documents.store.catalogs.previewLang,
        );
      }
      container.sim.sim.names = documents.store.workspaceNames;
    }
  }

  void tick() {
    for (final WorldContainer container in standing.values) {
      if (container.sim.autoAnimated) container.sim.tick(1);
    }
  }

  /// Everything lies in them as at the start.
  void clear() {
    for (final WorldContainer container in _kept.values) {
      container.sim.dispose();
    }
    _kept.clear();
    standing.clear();
    beaten.clear();
  }
}
