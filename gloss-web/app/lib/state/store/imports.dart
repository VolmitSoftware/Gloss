part of '../editor_store.dart';

/// Text and files that become documents.
extension StoreImports on EditorStore {
  // --- import / export ------------------------------------------------------

  /// The active document's JSON, in whichever shape [docKind] says it is.
  String exportJson() =>
      _unreadText ??
      (_authored == null ? _docType.exportJson(this) : _snapshot());

  /// Says where an import's documents landed: to [onImported] when the shell
  /// listens, else [message] as a note.
  void _imported(List<ArrivedDocument> documents, [String? message]) {
    final EditorImportSink? sink = onImported;
    if (sink != null) {
      sink(documents, message);
    } else if (message != null) {
      onInfo?.call(message);
    }
  }

  /// The Gloss kind [decoded] looks like, or null when it is a menu or
  /// nothing recognizable. The kinds' shape checks are mutually exclusive
  /// (anchor / frames / title+lines under a versioned envelope), so registry
  /// order does not decide anything here.
  Object? _importShape(Object? decoded, String source) {
    if (decoded is! Map ||
        decoded['preset'] is! String ||
        decoded.containsKey('components') ||
        looksLikePreviewDoc(decoded) ||
        _glossKindOf(decoded) != null) {
      return decoded;
    }
    final Set<String> collections = _importPresets.collectionsForPreset(
      decoded['preset'] as String,
    );
    if (collections.length != 1) {
      throw const FormatException(
        'This preset does not identify one document kind. Open the intended kind and use its code editor.',
      );
    }
    return jsonDecode(_importPresets.resolve(collections.single, source));
  }

  GlossDocumentTypeAdapter? _glossKindOf(Object? decoded) {
    for (final DocumentTypeAdapter adapter in DocumentTypeRegistry.all) {
      if (adapter is GlossDocumentTypeAdapter && adapter.looksLike(decoded)) {
        return adapter;
      }
    }
    return null;
  }

  /// Imports [content] into a new workspace document. This is the safe default
  /// for global drag and drop; replacing the active document remains an
  /// explicit action in the import dialog.
  bool importJsonAsNewDocument(String name, String content) {
    if (!workspace.canWrite) {
      _failWorkspaceProtected();
      return false;
    }
    final Object? decoded;
    final Object? parsed;
    try {
      parsed = jsonDecode(content);
    } on FormatException {
      _fail('That file could not be read as JSON.');
      return false;
    }
    try {
      decoded = _importShape(parsed, content);
    } on FormatException catch (error) {
      _fail(error.message);
      return false;
    } catch (_) {
      _fail('That file could not be read as JSON.');
      return false;
    }
    final String requestedId = menuIdFromFileName(name);
    if (looksLikePreviewDoc(decoded)) {
      return _importPreviewAsNewDocument(requestedId, content);
    }
    final GlossDocumentTypeAdapter? gloss = _glossKindOf(decoded);
    if (gloss != null) {
      return _importGlossAsNewDocument(gloss, requestedId, content);
    }
    final String runtimeId = _availableRuntimeId(
      DocumentTypes.menu.kind,
      requestedId,
    );
    final bool created = newMenuDocumentFromJson(
      name: runtimeId,
      runtimeId: runtimeId,
      json: content,
    );
    if (created) {
      _imported(
        <ArrivedDocument>[
          (id: workspace.activeId!, kind: DocumentTypes.menu.kind),
        ],
        huiText('Imported {id} as a new menu', <String, Object?>{
          'id': runtimeId,
        }),
      );
    }
    return created;
  }

  bool _importGlossAsNewDocument(
    GlossDocumentTypeAdapter type,
    String requestedId,
    String content,
  ) {
    final GlossDoc parsed;
    try {
      parsed = type.decodeDoc(
        _importPresets.resolve(type.syncWireKind, content),
      );
    } on HuiFormatException catch (error) {
      _failResolved(
        () => huiText('{message} (at {path})', <String, Object?>{
          'message': error.message,
          'path': error.path,
        }),
      );
      return false;
    } catch (_) {
      _failResolved(
        () => huiText(
          'That file could not be read as a {document} document.',
          <String, Object?>{'document': type.noun},
        ),
      );
      return false;
    }
    final WorkspaceDoc? existing = _fixedGlossDocument(type);
    if (existing != null) {
      if (!openDocument(existing.id)) return false;
      _replaceImportedGloss(parsed, content);
      _imported(<ArrivedDocument>[(id: existing.id, kind: type.kind)]);
      return true;
    }
    final String runtimeId =
        type.fixedRuntimeId ?? _availableRuntimeId(type.kind, requestedId);
    flushAutosave();
    final WorkspaceDoc created = workspace.create(
      title: runtimeId,
      runtimeId: runtimeId,
      json: content,
      kind: type.kind,
      presetContext: workspace.active?.presetContext,
    );
    _adoptActiveDocument();
    _imported(
      <ArrivedDocument>[(id: created.id, kind: type.kind)],
      huiText('Imported {id} as a new {document}', <String, Object?>{
        'id': runtimeId,
        'document': type.noun,
      }),
    );
    return true;
  }

  void _replaceImportedGloss(GlossDoc parsed, String source) {
    final String before = _snapshot();
    _setGlossDoc(parsed);
    _resetAuthoredSource(source);
    _animationCache = null;
    _emojiCache = null;
    _namesCache = null;
    _glyphCache = null;
    _pushUndo('import JSON', before, coalesce: false);
    _afterChange();
  }

  bool _importPreviewAsNewDocument(String requestedId, String content) {
    try {
      decodeHuiPreviewDoc(
        _importPresets.resolve(
          DocumentTypes.containerPreview.syncWireKind,
          content,
        ),
      );
    } on HuiFormatException catch (error) {
      _failResolved(
        () => huiText('{message} (at {path})', <String, Object?>{
          'message': error.message,
          'path': error.path,
        }),
      );
      return false;
    } catch (_) {
      _fail('That file could not be read as a container-preview document.');
      return false;
    }
    final String runtimeId = _availableRuntimeId(
      DocumentTypes.containerPreview.kind,
      requestedId,
    );
    flushAutosave();
    final WorkspaceDoc created = workspace.create(
      title: runtimeId,
      runtimeId: runtimeId,
      json: content,
      kind: DocumentTypes.containerPreview.kind,
      presetContext: workspace.active?.presetContext,
    );
    _adoptActiveDocument();
    _imported(
      <ArrivedDocument>[
        (id: created.id, kind: DocumentTypes.containerPreview.kind),
      ],
      huiText('Imported {id} as a new preview', <String, Object?>{
        'id': runtimeId,
      }),
    );
    return true;
  }

  /// The name on the server that a document of [kind] gets from the file
  /// called [name].
  String runtimeIdFromFile(WorkspaceDocKind kind, String name) =>
      _availableRuntimeId(kind, menuIdFromFileName(name));

  String _availableRuntimeId(WorkspaceDocKind kind, String requestedId) {
    final Set<String> taken = <String>{
      for (final WorkspaceDoc document in workspace.docs)
        if (document.kind == kind && document.runtimeId != null)
          document.runtimeId!.toLowerCase(),
    };
    final String canonical = sanitizeMenuId(requestedId);
    if (!taken.contains(canonical.toLowerCase())) return canonical;
    final List<String> segments = canonical.split('/');
    final String prefix = segments.length == 1
        ? ''
        : '${segments.take(segments.length - 1).join('/')}/';
    final String canonicalLeaf = segments.last;
    final RegExpMatch? match = RegExp(r'^(.*)-(\d+)$')
        .firstMatch(canonicalLeaf);
    final String leaf = match?.group(1) ?? canonicalLeaf;
    final int start = match == null
        ? 2
        : (int.tryParse(match.group(2)!) ?? 1) + 1;
    for (int index = start; index < start + 100000; index++) {
      final String number = index.toString().padLeft(2, '0');
      final String suffix = '-$number';
      final int available = math.min(
        huiMaxMenuIdSegmentLength - suffix.length,
        huiMaxMenuIdLength - prefix.length - suffix.length,
      );
      final String base = leaf.substring(0, math.min(leaf.length, available));
      final String candidate = '$prefix$base$suffix';
      if (!taken.contains(candidate.toLowerCase()) &&
          !taken.contains('$prefix$base-$index'.toLowerCase())) {
        return candidate;
      }
    }
    return sanitizeMenuId('$prefix${DateTime.now().microsecondsSinceEpoch}');
  }
}
