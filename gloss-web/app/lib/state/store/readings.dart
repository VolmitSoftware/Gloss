part of '../editor_store.dart';

/// Every document of the workspace, for pages that show more than the open one.
extension StoreReadings on EditorStore {
  /// The file with the presets of [document]: what it brought along, else the
  /// one of the workspace.
  String? presetTextOf(WorkspaceDoc document) {
    if (_isPresets(document)) return null;
    return document.presetContext ??
        workspace.docs.where(_isPresets).firstOrNull?.json;
  }

  static bool _isPresets(WorkspaceDoc document) =>
      DocumentTypeRegistry.of(document.kind).syncWireKind == 'presets';

  /// The open document with every edit that is not saved yet, or any other one
  /// as it is stored.
  DocumentReading readingOf(WorkspaceDoc document) {
    final DocumentTypeAdapter type = DocumentTypeRegistry.of(document.kind);
    if (document.id == workspace.activeId) {
      return DocumentReading(
        document: document,
        type: type,
        model: isPanelDoc ? panelDoc : _glossDoc ?? _previewDoc ?? _menu,
        text: () => jsonEncode(this.json),
        unread: _unread,
      );
    }
    final DocumentPresets presets = _presetsFor(document);
    if (type == DocumentTypes.panel) return _panelReading(document, presets);
    WorkspaceDoc whole = document;
    try {
      whole = _StoreAdoption._withText(
        document,
        presets.resolve(type.syncWireKind, document.json),
      );
    } on FormatException {
      // It says itself what is wrong with it, or its presets had no part in it.
    }
    final AdoptedDocument adopted = type.adopt(whole);
    return DocumentReading(
      document: document,
      type: type,
      model: adopted.model,
      text: adopted.unread == null
          ? () => switch (adopted.model) {
              final HuiMenu menu => encodeHuiMenu(menu),
              final HuiPreviewDoc doc => encodeHuiPreviewDoc(doc),
              final GlossDoc doc =>
                (type as GlossDocumentTypeAdapter).encodeDoc(doc),
              _ => whole.json,
            }
          : () => '{}',
      unread: adopted.unread,
    );
  }

  DocumentReading _panelReading(
    WorkspaceDoc document,
    DocumentPresets presets,
  ) {
    final WorkspacePanelDecodeResult read = decodeWorkspacePanel(document.json);
    WorkspacePanelData data = read.data;
    if (data.runtimeBoard case final Map<String, dynamic> authored
        when read.warning == null) {
      try {
        data = data.copyWith(
          runtimeBoard: jsonDecode(
            presets.resolve('panel', jsonEncode(authored)),
          ) as Map<String, dynamic>,
        );
      } on FormatException {
        // The board then stands as its file says.
      }
    }
    return DocumentReading(
      document: document,
      type: DocumentTypes.panel,
      model: data,
      text: () => encodeWorkspacePanel(data),
    );
  }
}
