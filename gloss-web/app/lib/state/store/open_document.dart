part of '../editor_store.dart';

/// The open document by its kind.
extension StoreOpenDocument on EditorStore {
  WorkspacePanelDecodeResult? get activePanel {
    if (!isPanelDoc) return null;
    final WorkspaceDoc? doc = workspace.active;
    if (doc == null) return null;
    if (_panelCacheSource == doc.json &&
        identical(_panelCachePresets, _activePresets)) {
      return _panelCache;
    }
    final WorkspacePanelDecodeResult decoded = decodeWorkspacePanel(doc.json);
    final Map<String, dynamic>? authored = decoded.data.runtimeBoard;
    _panelCacheSource = doc.json;
    _panelCachePresets = _activePresets;
    if (authored == null || decoded.warning != null) {
      return _panelCache = decoded;
    }
    try {
      final Map<String, dynamic> resolved = jsonDecode(
        _activePresets.resolve('panel', jsonEncode(authored)),
      ) as Map<String, dynamic>;
      return _panelCache = WorkspacePanelDecodeResult(
        decoded.data.copyWith(runtimeBoard: resolved),
        null,
      );
    } on FormatException catch (failure) {
      return _panelCache = WorkspacePanelDecodeResult(
        decoded.data,
        failure.message,
      );
    }
  }

  GlossNamesCatalog get workspaceNames {
    final GlossNamesCatalog? cached = _namesCache;
    if (cached != null) return cached;
    final GlossDoc? active = glossDoc;
    if (active is GlossNamesDoc) return _namesCache = active.catalog;
    for (final WorkspaceDoc doc in workspace.docs) {
      if (doc.kind != DocumentTypes.names.kind) continue;
      try {
        return _namesCache = decodeGlossNamesDoc(
          _presetsFor(doc).resolve('names', doc.json),
        ).catalog;
      } on FormatException {
        return const GlossNamesCatalog();
      } on HuiFormatException {
        return const GlossNamesCatalog();
      }
    }
    return const GlossNamesCatalog();
  }

  /// The glyphs of every glyph document, with the sizes of their images.
  GlyphSheet get workspaceGlyphs {
    final GlyphSheet? cached = _glyphCache;
    if (cached != null) return cached;
    final Map<String, GlossGlyphDoc> documents = <String, GlossGlyphDoc>{};
    for (final WorkspaceDoc doc in workspace.docs) {
      final String? id = doc.runtimeId;
      if (doc.kind != DocumentTypes.glyph.kind || id == null) continue;
      if (doc.id == workspace.activeId && _glossDoc is GlossGlyphDoc) {
        documents[id] = _glossDoc! as GlossGlyphDoc;
        continue;
      }
      try {
        documents[id] = decodeGlossGlyphDoc(
          _presetsFor(doc).resolve('glyph', doc.json),
        );
      } on FormatException {
        continue;
      } on HuiFormatException {
        continue;
      }
    }
    return _glyphCache = GlyphSheet.of(
      documents,
      sizeOf: (String path) => switch (_images?.byPath(path)) {
        final StoredImage image => (width: image.width, height: image.height),
        null => null,
      },
    );
  }

  GlossHologramDoc? get hologramDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossHologramDoc ? doc : null;
  }

  /// The active animation, or null while another kind is open.
  GlossAnimationDoc? get animationDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossAnimationDoc ? doc : null;
  }

  /// The active scoreboard, or null while another kind is open.
  GlossScoreboardDoc? get scoreboardDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossScoreboardDoc ? doc : null;
  }

  /// The active surface, or null while another kind is open.
  GlossSurfaceDoc? get surfaceDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossSurfaceDoc ? doc : null;
  }

  /// The active MOTD document, or null while another kind is open.
  GlossMotdDoc? get motdDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossMotdDoc ? doc : null;
  }

  /// The active connection-message document, or null while another kind is
  /// open.
  GlossConnectionsDoc? get connectionsDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossConnectionsDoc ? doc : null;
  }

  /// The active emoji document, or null while another kind is open.
  GlossEmojiDoc? get emojiDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossEmojiDoc ? doc : null;
  }

  /// The active bubble style, or null while another kind is open.
  GlossBubbleStyleDoc? get bubbleStyleDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossBubbleStyleDoc ? doc : null;
  }

  GlossDamageIndicatorsDoc? get damageIndicatorsDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossDamageIndicatorsDoc ? doc : null;
  }

  GlossEntityOverlaysDoc? get entityOverlaysDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossEntityOverlaysDoc ? doc : null;
  }

  /// The active tablist, or null while another kind is open.
  GlossTablistDoc? get tablistDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossTablistDoc ? doc : null;
  }

  GlossRealDropSettingsDoc? get realDropSettingsDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossRealDropSettingsDoc ? doc : null;
  }

  GlossInventoryDoc? get inventoryDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossInventoryDoc ? doc : null;
  }

  GlossNameplateDoc? get nameplateDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossNameplateDoc ? doc : null;
  }

  GlossNametagDoc? get nametagDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossNametagDoc ? doc : null;
  }

  GlossMarkerDoc? get markerDoc {
    final GlossDoc? doc = _glossDoc;
    return doc is GlossMarkerDoc ? doc : null;
  }
}
