import 'dart:convert';

import '../l10n/hui_localizations.dart';
import '../logic/image_paths.dart' show huiFormatBytes;
import '../services/image_library.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';

/// Every picture of a workspace is a PNG, so a text that ends like one names
/// a picture, in whatever kind of document it stands.
final RegExp _path = RegExp(r'"(?:[^"\\]|\\.)*\.png"');

/// The pictures that [json] names, in its order.
Set<String> imagesIn(String json) => <String>{
  for (final RegExpMatch match in _path.allMatches(json))
    if (jsonDecode(match[0]!) case final String path when !path.contains('://'))
      path,
};

/// Which documents use which picture. It reads a document again only after its
/// text changed.
final class ImageUse {
  final Map<String, (String, Set<String>)> _known =
      <String, (String, Set<String>)>{};

  Map<String, List<WorkspaceDoc>> of(Workspace workspace) {
    final Map<String, List<WorkspaceDoc>> users =
        <String, List<WorkspaceDoc>>{};
    for (final WorkspaceDoc doc in workspace.docs) {
      final (String, Set<String>)? before = _known[doc.id];
      final Set<String> paths = before != null && identical(before.$1, doc.json)
          ? before.$2
          : imagesIn(doc.json);
      _known[doc.id] = (doc.json, paths);
      for (final String path in paths) {
        (users[path] ??= <WorkspaceDoc>[]).add(doc);
      }
    }
    return users;
  }
}

/// Renames a picture, and what the documents call it. Returns why not, or
/// null.
String? renameImage(OpenWorkspace open, String from, String wanted) {
  final String cleaned = sanitizeImagePath(wanted);
  final int dot = cleaned.lastIndexOf('.');
  // Everything is stored as PNG, whatever somebody types.
  final String to =
      '${dot > cleaned.lastIndexOf('/') + 1 ? cleaned.substring(0, dot) : cleaned}.png';
  if (to == from) return null;
  final String? problem = validateImagePath(to);
  if (problem != null) return problem;
  open.store.flushAutosave();
  final String? active = open.workspace.activeId;
  final Map<String, String> changed = <String, String>{
    for (final WorkspaceDoc doc in open.workspace.docs)
      if (imagesIn(doc.json).contains(from))
        doc.id: _renamed(doc.json, from, to),
  };
  if (!open.images.rename(from, to)) {
    return open.images.lastError ?? huiText('Rename failed.');
  }
  if (changed.remove(active) != null) {
    open.store.writeAuthored(
      'rename image',
      jsonDecode(_renamed(jsonEncode(open.store.authoredJson), from, to))
          as Map<String, Object?>,
      step: true,
    );
  }
  if (changed.isNotEmpty) {
    open.workspace.updateDocuments(<WorkspaceDocumentUpdate>[
      for (final MapEntry<String, String> doc in changed.entries)
        WorkspaceDocumentUpdate(documentId: doc.key, json: doc.value),
    ]);
  }
  return null;
}

String _renamed(String json, String from, String to) => json.replaceAllMapped(
  _path,
  (Match match) => jsonDecode(match[0]!) == from ? jsonEncode(to) : match[0]!,
);

/// Saves every picture as the archive that the folder of the server takes.
Future<void> saveImages(EditorSession session, ImageLibrary images) async {
  final List<int> bytes = await images.exportZipBytes();
  if (!await session.saveFile('images.zip', bytes, type: 'application/zip')) {
    return;
  }
  session.messages.done(
    huiText('Saved images.zip ({huiFormatBytes})', <String, Object?>{
      'huiFormatBytes': huiFormatBytes(bytes.length),
    }),
    slot: 'file',
  );
}

Future<void> saveImage(EditorSession session, StoredImage image) async {
  final List<int>? bytes = decodeDataUriBytes(image.dataUri);
  if (bytes == null) {
    session.messages.problem(huiText('That image could not be decoded.'));
    return;
  }
  final String name = image.path.substring(image.path.lastIndexOf('/') + 1);
  if (await session.saveFile(name, bytes, type: 'image/png')) {
    session.messages.done(
      huiText('Saved {fileName}', <String, Object?>{'fileName': name}),
      slot: 'file',
    );
  }
}

/// Takes a picture out of the workspace, with Undo.
void deleteImage(EditorSession session, OpenWorkspace open, StoredImage image) {
  open.images.remove(image.path);
  if (open.images.contains(image.path)) {
    if (open.images.lastError case final String problem) {
      session.messages.problem(problem);
    }
    return;
  }
  session.messages.undo(
    huiText('Deleted {name}', <String, Object?>{'name': image.path}),
    () => open.images.restore(<StoredImage>[image]),
    slot: 'images',
  );
}
