import '../../doctype/doctype.dart';
import '../../logic/document_presets.dart';
import '../../logic/preview_sim.dart' show PreviewLangCatalog;
import '../../logic/text/strings_catalog.dart';
import '../../model/gloss_doc.dart';
import '../../model/gloss_strings.dart';
import '../../model/json_codec.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';

/// What `lang()` answers in the texts of a workspace. The player reads the
/// language of the strings document that is open, else English.
final class WorkspaceStrings {
  WorkspaceStrings._(this._made, this._strings);

  static final Expando<WorkspaceStrings> _known = Expando<WorkspaceStrings>();

  final List<Object?> _made;
  final GlossStrings _strings;

  static GlossStrings of(EditorStore store, PreviewLangCatalog messages) {
    // The workspace has an open document only once it is saved.
    final GlossDoc? open = store.glossDoc;
    final List<Object?> made = <Object?>[
      messages,
      store.workspace.activeId,
      if (open is GlossStringsDoc) store.glossRevision,
      for (final WorkspaceDoc doc in store.workspace.docs)
        if (doc.kind == DocumentTypes.strings.kind ||
            doc.kind == DocumentTypes.presets.kind)
          doc.json,
    ];
    final WorkspaceStrings? before = _known[store];
    if (before != null && _same(before._made, made)) return before._strings;
    final DocumentPresets presets = DocumentPresets.shared(
      <String>[
        for (final WorkspaceDoc doc in store.workspace.docs)
          if (doc.kind == DocumentTypes.presets.kind) doc.json,
      ].firstOrNull,
    );
    String locale = StringsCatalog.rootLocale;
    final List<GlossStringsDoc> documents = <GlossStringsDoc>[];
    for (final WorkspaceDoc doc in store.workspace.docs) {
      if (doc.kind != DocumentTypes.strings.kind) continue;
      final bool isOpen = doc.id == store.workspace.activeId;
      final GlossStringsDoc strings;
      try {
        strings = isOpen && open is GlossStringsDoc
            ? open
            : decodeGlossStringsDoc(presets.resolve('strings', doc.json));
      } on FormatException {
        continue;
      } on HuiFormatException {
        continue;
      }
      documents.add(strings);
      if (isOpen) {
        locale = StringsCatalog.canonicalLocale(strings.locale) ?? locale;
      }
    }
    final GlossStrings strings = GlossStrings(
      StringsCatalog.of(documents),
      locale: locale,
      messages: (String key, List<Object?> values) =>
          messages.template(key) == null ? null : messages.render(key, values),
    );
    _known[store] = WorkspaceStrings._(made, strings);
    return strings;
  }

  static bool _same(List<Object?> a, List<Object?> b) =>
      a.length == b.length &&
      a.indexed.every(((int, Object?) it) => b[it.$1] == it.$2);
}
