/// Which documents name a document, and which it names.
library;

import 'package:mcp_link/mcp_link.dart';

import '../state/workspace.dart';
import 'document_references.dart';
import 'workspace_files.dart';

final class ReferenceTools {
  const ReferenceTools(this._files);

  final WorkspaceFiles _files;

  Future<Json> references(ToolCall call) async {
    final WorkspaceDoc document = await _files.documentAt(call.text('path')!);
    final DocumentReferences references = DocumentReferences(<NamedDocument>[
      for (final WorkspaceDoc each in _files.workspace.docs) named(each),
    ]);
    final NamedDocument asked = named(document);
    final Map<String, List<String>> uses = <String, List<String>>{};
    for (final ({NamedDocument named, List<Object> at}) each
        in references.usesOf(asked)) {
      (uses[each.named.path] ??= <String>[]).add(pointerOf(each.at));
    }
    final int unread = _files.unread;
    return <String, Object?>{
      'revision': _files.revision,
      'path': asked.path,
      'uses': _places(uses),
      'usedBy': placesOf(references.usersOf(asked)),
      if (unread > 0) 'unread': unread,
    };
  }

  NamedDocument named(WorkspaceDoc document) => (
    kind: document.kind,
    id: document.runtimeId ?? document.title,
    path: _files.pathOf(document),
    file: _files.isAway(document) ? null : _files.fileOf(document),
  );

  /// [places] by their document.
  static List<Json> placesOf(List<NamingPlace> places) {
    final Map<String, List<String>> found = <String, List<String>>{};
    for (final NamingPlace each in places) {
      (found[each.document.path] ??= <String>[]).add(pointerOf(each.at));
    }
    return _places(found);
  }

  static List<Json> _places(Map<String, List<String>> places) => <Json>[
    for (final MapEntry<String, List<String>> each in places.entries)
      <String, Object?>{'path': each.key, 'at': each.value},
  ];
}
