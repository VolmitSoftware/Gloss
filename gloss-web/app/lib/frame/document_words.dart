import '../config/kind_groups.dart';
import '../doctype/doctype.dart';
import '../state/workspace.dart';

final RegExp _between = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

String _words(String text) => text.toLowerCase().replaceAll(_between, '');

/// Whether both only differ in case, spaces and marks.
bool sameWords(String a, String b) => _words(a) == _words(b);

/// `Hologram showcase`, for a line that names no kind elsewhere.
String kindAndTitle(WorkspaceDoc document) {
  final String kind = kindSingular(document.kind);
  return sameWords(kind, document.title)
      ? document.title
      : '$kind ${document.title}';
}

/// What the library calls [document] where that is the name of its kind, unless
/// its title says the same.
String? kindBeside(WorkspaceDoc document) {
  if (DocumentTypeRegistry.of(document.kind).fixedRuntimeId == null) {
    return null;
  }
  final String kind = kindSingular(document.kind);
  return sameWords(document.title, kind) ? null : kind;
}

/// The runtime id of [document], unless its title already says it.
String? idBeside(WorkspaceDoc document) {
  final String? id = document.runtimeId;
  return id == null || sameWords(document.title, id) ? null : id;
}
