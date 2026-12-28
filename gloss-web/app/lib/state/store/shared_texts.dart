part of '../editor_store.dart';

extension _StoreSharedTexts on EditorStore {
  List<GlossEmojiEntry> _emojiEntries() {
    final List<GlossEmojiEntry>? cached = _emojiCache;
    if (cached != null) return cached;
    final Map<String, GlossEmojiEntry> byId = <String, GlossEmojiEntry>{
      for (final GlossEmojiEntry entry in _catalogs.emoji) entry.id: entry,
    };
    final WorkspaceDocKind? kind = DocumentTypeRegistry.byWireKind('emoji')
        ?.kind;
    if (kind != null) {
      for (final WorkspaceDoc doc in workspace.docs) {
        final String? id = doc.runtimeId;
        if (doc.kind != kind || id == null) continue;
        // The stored JSON lags the live model by the autosave debounce, so
        // the open emoji resolves from the model itself below.
        GlossEmojiDoc? model;
        if (doc.id == workspace.activeId && _glossDoc is GlossEmojiDoc) {
          model = _glossDoc! as GlossEmojiDoc;
        } else {
          try {
            model = decodeGlossEmojiDoc(
              _presetsFor(doc).resolve('emoji', doc.json),
            );
          } catch (_) {
            // An unreadable document substitutes nothing, exactly like a
            // file the plugin's registry failed to parse.
            continue;
          }
        }
        byId[id] = GlossEmojiEntry(
          id: id,
          trigger: model.trigger,
          glyph: model.resolvedGlyph,
          enabled: model.enabled,
          show: model.extras['show'],
          fromWorkspace: true,
        );
      }
    }
    final List<GlossEmojiEntry> built = byId.values.toList()
      ..sort((GlossEmojiEntry a, GlossEmojiEntry b) => a.id.compareTo(b.id));
    _emojiCache = built;
    return built;
  }

  Map<String, GlossAnimationDoc?> _animationDocs() {
    final Map<String, GlossAnimationDoc?>? cached = _animationCache;
    if (cached != null) return cached;
    final Map<String, GlossAnimationDoc?> built = <String, GlossAnimationDoc?>{
      for (final MapEntry<String, GlossAnimationDoc Function()> entry
          in shippedGlossAnimationBuilders.entries)
        entry.key: entry.value(),
    };
    final WorkspaceDocKind? kind = DocumentTypeRegistry.byWireKind('animation')
        ?.kind;
    if (kind != null) {
      for (final WorkspaceDoc doc in workspace.docs) {
        final String? id = doc.runtimeId;
        if (doc.kind != kind || id == null) continue;
        // The stored JSON lags the live model by the autosave debounce, so
        // the open animation resolves from the model itself below.
        if (doc.id == workspace.activeId && _glossDoc is GlossAnimationDoc) {
          built[id] = _glossDoc! as GlossAnimationDoc;
          continue;
        }
        try {
          built[id] = decodeGlossAnimationDoc(
            _presetsFor(doc).resolve('animation', doc.json),
          );
        } catch (_) {
          built[id] = null;
        }
      }
    }
    _animationCache = built;
    return built;
  }
}
