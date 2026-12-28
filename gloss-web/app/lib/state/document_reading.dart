import 'dart:convert';

import '../doctype/doctype.dart';
import 'workspace.dart';

/// A document of the workspace as the server would read it: presets filled in,
/// whether it is open in the editor or not.
final class DocumentReading {
  DocumentReading({
    required this.document,
    required this.type,
    required this.model,
    required this._text,
    this.unread,
  });

  final WorkspaceDoc document;
  final DocumentTypeAdapter type;

  /// The JSON model of the kind. A blank one for a file that cannot be read.
  final Object? model;

  /// Why it cannot be read.
  final UnreadReason? unread;
  final String Function() _text;

  /// The id in the workspace, and the name of the file.
  String get id => document.id;
  String get runtimeId => document.runtimeId ?? document.title;

  /// The whole document with every value that the model fills in.
  late final Map<String, Object?> json = switch (jsonDecode(_text())) {
    final Map<String, Object?> json => json,
    _ => const <String, Object?>{},
  };
}
