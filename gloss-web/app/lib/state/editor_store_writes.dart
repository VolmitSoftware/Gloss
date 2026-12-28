part of 'editor_store.dart';

/// Reading and writing the open document as JSON, for the settings that name
/// their value by its place in the file.
extension EditorStoreWrites on EditorStore {
  /// The open document as the server would read it, presets filled in.
  Map<String, Object?> get json {
    if (_jsonRevision == _documentRevision) return _json;
    _jsonRevision = _documentRevision;
    return _json = !hasActiveDocument
        ? const <String, Object?>{}
        : _mapOf(
            _unreadText ??
                (isPanelDoc
                    ? encodeWorkspacePanel(
                        panelDoc ?? const WorkspacePanelData(),
                      )
                    : _canonicalSnapshot()),
          );
  }

  /// What the file itself holds, without what presets and defaults add.
  Map<String, Object?> get authoredJson {
    if (_authoredRevision == _documentRevision) return _authoredMap;
    _authoredRevision = _documentRevision;
    return _authoredMap = !hasActiveDocument
        ? const <String, Object?>{}
        : _mapOf(_snapshot());
  }

  /// Why the document cannot be changed: its presets cannot be read.
  String? get presetFailure => _presetFailure?.call();

  /// Why the file cannot be read. Only Code can change it then.
  UnreadReason? get unread => _unread;

  /// Makes [json], in the shape of [EditorStoreWrites.json], the open
  /// document. Changes with the same [label] less than 700 ms apart are one
  /// undo step unless [step] asks for one of its own. Values a preset gives
  /// stay out of the file. Null when it was written, else why not, and then
  /// nothing changed.
  String? writeJson(
    String label,
    Map<String, Object?> json, {
    bool step = false,
  }) => _write(label, jsonEncode(json), authored: false, step: step);

  /// Makes [json] the file, in the shape of [authoredJson]. Taking a key out
  /// of it gives the value back to the preset or the default.
  String? writeAuthored(
    String label,
    Map<String, Object?> json, {
    bool step = false,
  }) => _write(label, huiWriteJson(json), authored: true, step: step);

  String? _write(
    String label,
    String text, {
    required bool authored,
    required bool step,
  }) {
    if (!hasActiveDocument) return huiText('Nothing is open');
    if (!workspace.canWrite) {
      return workspace.lastError ?? huiText('Read only');
    }
    final String? failure = presetFailure ?? unread?.message;
    if (failure != null) return failure;
    if (isPanelDoc) {
      return _writePanel(label, text, authored: authored, step: step);
    }
    final Object model;
    try {
      model = _docType.decodeSnapshot(
        authored ? _activePresets.resolve(_docType.syncWireKind, text) : text,
      );
    } on HuiFormatException catch (error) {
      return error.message;
    } on FormatException catch (error) {
      return error.message;
    }
    final String before = _snapshot();
    final int parts = _partCount;
    _installModel(model);
    if (authored) _resetAuthoredSource(text);
    if (_snapshot() == before) {
      _notify();
      return null;
    }
    if (isPreviewDoc) {
      _prunePreviewSelection();
    } else {
      _pruneSelection();
    }
    _pushUndo(label, before, coalesce: !step && parts == _partCount);
    _afterChange();
    return null;
  }

  /// Adding or removing a part is a step of its own, however fast it follows
  /// the last one.
  int get _partCount =>
      lookComponents.length +
      _menu.variants.length +
      (_previewDoc?.elements.length ?? 0);

  String? _writePanel(
    String label,
    String text, {
    required bool authored,
    required bool step,
  }) {
    final WorkspacePanelDecodeResult decoded = decodeWorkspacePanel(text);
    final String? warning = decoded.warning;
    if (warning != null) return warning;
    if (!authored) {
      updatePanel(decoded.data, coalesce: !step, label: label);
      return null;
    }
    final String before = _snapshot();
    final String next = encodeWorkspacePanel(decoded.data);
    if (before == next) return null;
    if (!workspace.updateActive(json: next)) {
      return workspace.lastError ?? huiText('Read only');
    }
    _documentRevision++;
    _lastSavedAt = DateTime.now();
    _pushUndo(label, before, coalesce: !step);
    _notify();
    return null;
  }

  static Map<String, Object?> _mapOf(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      return const <String, Object?>{};
    }
    return decoded is Map<String, Object?>
        ? decoded
        : const <String, Object?>{};
  }

  // --- the text of the document ---------------------------------------------

  /// What Code shows and Download saves: the file of the document, for a flow
  /// map the world panel that is linked to it.
  String get codeText {
    if (!isPanelDoc) return exportJson();
    final Map<String, dynamic>? definition = panelDoc?.runtimeBoard;
    return definition == null ? '' : huiWriteJson(definition);
  }

  /// Why the server would not take [next] for the world panel [now], or null.
  String? _panelProblem(Map<String, dynamic> now, Map<String, dynamic> next) {
    for (final String key in const <String>[
      'schemaVersion',
      'id',
      'uuid',
      'revision',
    ]) {
      if (next[key] != now[key]) {
        return huiText(
          '{key} is owned by the server and cannot change.',
          <String, Object?>{'key': key},
        );
      }
    }
    final Set<String> menus = <String>{
      for (final WorkspaceDoc doc in workspace.docs)
        if (doc.kind == DocumentTypes.menu.kind) ?doc.runtimeId,
    };
    return menus.contains(next['rootMenuId'])
        ? editorSyncPanelDefinitionProblem(next, menus)
        : huiText('rootMenuId must name a menu in this workspace.');
  }

  // --- other documents ------------------------------------------------------

  /// What kind of document [text] is, with its presets filled in. Throws a
  /// [FormatException] or a [HuiFormatException] that says why it is none.
  ({DocumentTypeAdapter type, Object document}) readDocument(String text) {
    final Object? shape = _importShape(jsonDecode(text), text);
    final DocumentTypeAdapter type = DocumentTypeRegistry.detectTransferable(
      shape,
    );
    final bool isMenu = switch (shape) {
      final Map<Object?, Object?> file =>
        file.containsKey('components') || file.containsKey('offset'),
      _ => false,
    };
    // Whatever looks like nothing else counts as a menu there.
    if (type == DocumentTypes.menu && !isMenu) {
      throw FormatException(
        huiText('That JSON is not a supported Gloss runtime document.'),
      );
    }
    return (
      type: type,
      document: type.decodeSnapshot(
        _importPresets.resolve(type.syncWireKind, text),
      ),
    );
  }

  /// What the checks find in document [documentId], open or not.
  List<HuiIssue> problemsOf(String documentId) {
    if (documentId == workspace.activeId) return issues;
    final WorkspaceDoc? document = workspace.byId(documentId);
    if (document == null) return const <HuiIssue>[];
    return _problemsIn(document, () => _presetsFor(document));
  }

  /// What the checks would find in [text], a file of kind [kind], if it were
  /// a document of this workspace.
  List<HuiIssue> problemsIn(WorkspaceDocKind kind, String text) => _problemsIn(
    WorkspaceDoc(
      id: '',
      title: '',
      // It has none before it is added, and the checks read one.
      runtimeId: kind.name,
      json: text,
      updatedAt: 0,
      folderId: null,
      kind: kind,
    ),
    () => _importPresets,
  );

  List<HuiIssue> _problemsIn(
    WorkspaceDoc document,
    DocumentPresets Function() presets,
  ) {
    final DocumentTypeAdapter type = DocumentTypeRegistry.of(document.kind);
    final String json;
    try {
      json = type == DocumentTypes.panel
          ? document.json
          : presets().resolve(type.syncWireKind, document.json);
    } on FormatException catch (error) {
      return <HuiIssue>[
        HuiIssue(
          severity: HuiSeverity.error,
          path: 'preset',
          message: 'Could not resolve document presets: {message}',
          messageArguments: <String, Object?>{'message': error.message},
        ),
      ];
    }
    final AdoptedDocument adopted = type.adopt(
      WorkspaceDoc(
        id: document.id,
        title: document.title,
        runtimeId: document.runtimeId,
        json: json,
        updatedAt: document.updatedAt,
        folderId: document.folderId,
        kind: document.kind,
      ),
    );
    if (adopted.unread case final UnreadReason unread) {
      return <HuiIssue>[unread.issue];
    }
    return type.validate(_OtherDocument(this, adopted.model));
  }
}

/// A document that is not open, for the checks. Texts, images, animations and
/// emoji are those of the store.
final class _OtherDocument implements DocumentStateView {
  const _OtherDocument(this._store, this._model);

  final EditorStore _store;
  final Object? _model;

  @override
  WorkspacePanelData? get panelDoc => switch (_model) {
    final WorkspacePanelData panel => panel,
    _ => null,
  };

  @override
  HuiMenu get menu => switch (_model) {
    final HuiMenu menu => menu,
    _ => HuiMenu(),
  };

  @override
  HuiPreviewDoc? get previewDoc => switch (_model) {
    final HuiPreviewDoc doc => doc,
    _ => null,
  };

  @override
  GlossDoc? get glossDoc => switch (_model) {
    final GlossDoc doc => doc,
    _ => null,
  };

  @override
  GlossAnimationResolver get workspaceAnimations => _store.workspaceAnimations;

  @override
  GlossEmojiResolver get workspaceEmoji => _store.workspaceEmoji;

  @override
  HuiCatalogs get catalogs => _store.catalogs;

  @override
  ImageLibrary? get images => _store.images;

  @override
  ChatFilters get filters => _store.filters;

  @override
  CanvasScene resolveValidationScene() => buildCanvasScene(
    menu: menu,
    uiScale: 1,
    trueRender: false,
    togglePreview: _alwaysOn,
    textCache: _store._textCache,
    images: _store._images,
    catalogs: _store._catalogs,
    charCache: _store._charCache,
    animations: workspaceAnimations,
    emoji: workspaceEmoji,
  );

  static bool _alwaysOn(String id) => true;
}
