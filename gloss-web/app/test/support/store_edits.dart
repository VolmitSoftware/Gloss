import 'dart:convert';

import 'package:gloss_editor/doctype/document_type_registry.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/state/editor_store.dart';

extension MenuLookup on HuiMenu {
  HuiComponent? componentById(String id) => components
      .where((HuiComponent component) => component.id == id)
      .firstOrNull;
}

/// One edit of the open document through its typed model, written as the
/// screens write it, and nothing while another kind is open.
extension StoreEdits on EditorStore {
  void _edit<T extends GlossDoc>(
    String label,
    T? doc,
    void Function(T doc) change,
  ) {
    if (doc != null) mutateGloss(label, (GlossDoc doc) => change(doc as T));
  }

  void mutateGloss(String label, void Function(GlossDoc doc) change) {
    final GlossDoc? doc = glossDoc;
    if (doc == null) return;
    final GlossDoc next = DocumentTypeRegistry.of(
      docKind,
    ).decodeSnapshot(jsonEncode(doc.toJson())) as GlossDoc;
    change(next);
    writeJson(label, next.toJson());
  }

  void mutateHologram(
    String label,
    void Function(GlossHologramDoc doc) change,
  ) => _edit(label, hologramDoc, change);

  void mutateAnimation(
    String label,
    void Function(GlossAnimationDoc doc) change,
  ) => _edit(label, animationDoc, change);

  void mutateScoreboard(
    String label,
    void Function(GlossScoreboardDoc doc) change,
  ) => _edit(label, scoreboardDoc, change);

  void mutateSurface(String label, void Function(GlossSurfaceDoc doc) change) =>
      _edit(label, surfaceDoc, change);

  void mutateMotd(String label, void Function(GlossMotdDoc doc) change) =>
      _edit(label, motdDoc, change);

  void mutateEmoji(String label, void Function(GlossEmojiDoc doc) change) =>
      _edit(label, emojiDoc, change);

  void mutateBubbleStyle(
    String label,
    void Function(GlossBubbleStyleDoc doc) change,
  ) => _edit(label, bubbleStyleDoc, change);

  void mutateDamageIndicators(
    String label,
    void Function(GlossDamageIndicatorsDoc doc) change,
  ) => _edit(label, damageIndicatorsDoc, change);

  void mutateEntityOverlays(
    String label,
    void Function(GlossEntityOverlaysDoc doc) change,
  ) => _edit(label, entityOverlaysDoc, change);

  void mutateTablist(String label, void Function(GlossTablistDoc doc) change) =>
      _edit(label, tablistDoc, change);

  void mutateMarker(String label, void Function(GlossMarkerDoc doc) change) =>
      _edit(label, markerDoc, change);

  /// Puts a component at [offset], on the grid while snapping is on.
  void place(String id, Vec3 offset) =>
      setOffsets('move component', <String, Vec3>{id: snapVec(offset)});
}
