import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:gloss_editor/state/workspace_route.dart';

/// The link with which the server hands a menu over.
String menuImportHash(WorkspaceMenuImportEnvelope envelope) {
  final List<int> encoded = utf8.encode(jsonEncode(envelope.toJson()));
  final List<int> compressed = const GZipEncoder().encodeBytes(encoded);
  return '#/import/menu/${base64Url.encode(compressed).replaceAll('=', '')}';
}
