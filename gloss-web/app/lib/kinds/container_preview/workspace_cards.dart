import 'package:block_stage/block_stage.dart' show Vector3;

import '../../logic/preview_sim.dart';
import '../../logic/world_choice.dart';
import '../../model/json_codec.dart' show HuiFormatException;
import '../../model/preview_doc.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';
import 'container_things.dart';

/// The cards of a workspace by their names, as a server loads them.
final class WorkspaceCards {
  WorkspaceCards._(this.byId);

  factory WorkspaceCards.of(Workspace workspace) {
    final (int, WorkspaceCards)? known = _known[workspace];
    if (known != null && known.$1 == workspace.contentRevision) {
      return known.$2;
    }
    final WorkspaceCards read = WorkspaceCards._(<String, HuiPreviewDoc>{
      for (final WorkspaceDoc doc in workspace.docs)
        if (doc.kind == WorkspaceDocKind.containerPreview)
          if (doc.runtimeId case final String id) id: ?_read(doc.json),
    });
    _known[workspace] = (workspace.contentRevision, read);
    return read;
  }

  static final Expando<(int, WorkspaceCards)> _known =
      Expando<(int, WorkspaceCards)>();

  static HuiPreviewDoc? _read(String json) {
    try {
      return decodeHuiPreviewDoc(json);
    } on HuiFormatException {
      return null;
    }
  }

  final Map<String, HuiPreviewDoc> byId;

  /// The other card that a player gets for the container of the open one. Null
  /// when the open one wins.
  static String? winnerOver(EditorStore store) {
    final HuiPreviewDoc? card = store.previewDoc;
    final PreviewSim sim = store.previewSim.sim;
    if (card == null || card.match.special == 'locked') return null;
    if (sim.blockType.isEmpty) return null;
    final String? winner = WorkspaceCards.of(store.workspace).chosen(
      ContainerPlace(sim.blockType, Vector3.zero, isEntity: sim.isEntity),
    );
    return winner == store.menuId ? null : winner;
  }

  /// The card that a player gets for [place]. Null when none is for it.
  String? chosen(ContainerPlace place, {bool mayOpen = true}) {
    if (!mayOpen) return specialCard(byId, 'locked');
    if (place.name == 'ENDER_CHEST') {
      if (specialCard(byId, 'enderChest') case final String card) return card;
    }
    return chosenCard(
      byId,
      block: place.isEntity ? null : place.name,
      entity: place.isEntity ? place.name : null,
      holdsItems: place.isEntity && place.name != 'FURNACE_MINECART',
    );
  }
}
