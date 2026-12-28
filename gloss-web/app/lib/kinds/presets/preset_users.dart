import 'dart:convert';

import '../../logic/document_presets.dart';
import '../../state/workspace.dart';
import 'preset_document.dart';

/// Which documents of a workspace take values from the presets.
///
/// ```dart
/// final PresetUsers users = PresetUsers(workspace, catalog);
/// final List<WorkspaceDoc> signs = users.of((collection: 'holograms', name: 'sign'));
/// ```
final class PresetUsers {
  PresetUsers(this._workspace, this._catalog);

  final Workspace _workspace;

  /// The file with the presets, as it stands in the editor.
  final Map<String, Object?> _catalog;

  /// By title. The default values of a collection reach all of its documents,
  /// and a preset reaches those of the ones that extend it.
  List<WorkspaceDoc> of(PresetPlace place) {
    final WorkspaceDocKind? kind = presetKinds[place.collection];
    final String? name = place.name;
    return <WorkspaceDoc>[
      for (final WorkspaceDoc document in _workspace.docs)
        if (document.kind == kind &&
            (name == null || _chain(place.collection, document).contains(name)))
          document,
    ]..sort((WorkspaceDoc a, WorkspaceDoc b) => a.title.compareTo(b.title));
  }

  List<String> _chain(String collection, WorkspaceDoc document) {
    try {
      final Object? file = jsonDecode(document.json);
      if (file is Map<String, Object?>) {
        if (file['preset'] case final String preset) {
          return <String>[
            preset,
            ...DocumentPresets.parentsOf(_catalog, collection, preset),
          ];
        }
      }
    } on FormatException {
      // A file that cannot be read uses nothing.
    }
    return const <String>[];
  }

  /// The first preset that a document uses, or else the first default values
  /// that reach one.
  PresetPlace? get first {
    PresetPlace? defaults;
    for (final String collection in presetKinds.keys) {
      if (_catalog['presets'] case final Map<String, Object?> all) {
        if (all[collection] case final Map<String, Object?> named) {
          for (final String name in named.keys) {
            final PresetPlace place = (collection: collection, name: name);
            if (of(place).isNotEmpty) return place;
          }
        }
      }
      if (_catalog['defaults'] case final Map<String, Object?> all
          when defaults == null && all[collection] is Map<String, Object?>) {
        final PresetPlace place = (collection: collection, name: null);
        if (of(place).isNotEmpty) defaults = place;
      }
    }
    return defaults;
  }
}
