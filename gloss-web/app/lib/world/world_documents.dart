import '../model/runtime_panel_definition.dart';
import '../state/document_reading.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import '../state/workspace_panel.dart';

/// The documents of a whole workspace, read once for each text they had.
final class WorldDocuments {
  WorldDocuments(this.store, {this.only}) {
    refresh();
  }

  final EditorStore store;

  /// Leaves out what does not belong into the world. Null takes everything.
  final bool Function(WorkspaceDoc document)? only;

  final Map<String, (Object, DocumentReading)> _kept =
      <String, (Object, DocumentReading)>{};
  List<DocumentReading> _all = const <DocumentReading>[];
  final Map<Type, Map<String, Object>> _byKind = <Type, Map<String, Object>>{};
  int _revision = 0;

  /// Goes up whenever some document reads differently.
  int get revision => _revision;

  /// By the names of their files.
  List<DocumentReading> get all => _all;
  bool get isEmpty => _all.isEmpty;

  /// Reads what changed since the last time. True when something did.
  bool refresh() {
    final List<DocumentReading> next = <DocumentReading>[
      for (final WorkspaceDoc document in store.workspace.docs)
        if (only?.call(document) ?? true) _read(document),
    ];
    final Set<String> ids = <String>{
      for (final DocumentReading it in next) it.id,
    };
    _kept.removeWhere((String id, _) => !ids.contains(id));
    next.sort((DocumentReading a, DocumentReading b) {
      final int named = a.runtimeId.compareTo(b.runtimeId);
      if (named != 0) return named;
      final int kind = a.type.kind.name.compareTo(b.type.kind.name);
      return kind != 0 ? kind : a.id.compareTo(b.id);
    });
    if (next.length == _all.length &&
        next.indexed.every(
          ((int, DocumentReading) it) => identical(it.$2, _all[it.$1]),
        )) {
      return false;
    }
    _all = next;
    _byKind.clear();
    _revision++;
    return true;
  }

  DocumentReading _read(WorkspaceDoc document) {
    final Object key = document.id == store.workspace.activeId
        ? (document.runtimeId, store.documentRevision)
        : (document.runtimeId, document.json, store.presetTextOf(document));
    final (Object, DocumentReading)? known = _kept[document.id];
    if (known != null && known.$1 == key) return known.$2;
    final DocumentReading reading = store.readingOf(document);
    _kept[document.id] = (key, reading);
    return reading;
  }

  DocumentReading? byId(String id) => _kept[id]?.$2;

  /// Every readable document with the model [T], by the name of its file. Two
  /// files of one kind cannot have the same name.
  Map<String, T> of<T extends Object>() => (_byKind[T] ??= <String, Object>{
    for (final DocumentReading reading in readingsOf<T>())
      reading.runtimeId: reading.model!,
  }).cast<String, T>();

  Iterable<DocumentReading> readingsOf<T extends Object>() =>
      _all.where((DocumentReading it) => it.unread == null && it.model is T);

  /// The reading behind the name that [of] gives.
  DocumentReading? named<T extends Object>(String? runtimeId) {
    if (runtimeId == null) return null;
    for (final DocumentReading reading in readingsOf<T>()) {
      if (reading.runtimeId == runtimeId) return reading;
    }
    return null;
  }

  /// The world panel that a flow map is linked to.
  static RuntimePanelDefinition? boardOf(DocumentReading reading) {
    if (reading.model case WorkspacePanelData(
      :final Map<String, dynamic> runtimeBoard,
    )) {
      try {
        return RuntimePanelDefinition.fromJson(runtimeBoard);
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}
