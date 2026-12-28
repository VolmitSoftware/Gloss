import 'dart:convert';

import '../../state/workspace.dart';

/// The documents that a behavior opens or sends: the menus, inventories and
/// surfaces that its actions and triggers name, and what those name in turn.
///
/// ```dart
/// BehaviorReach.of(workspace, id, json).contains(document);
/// ```
final class BehaviorReach {
  const BehaviorReach._(this._ids);

  /// [json] is the text of the behavior [id] as it stands in the editor.
  factory BehaviorReach.of(Workspace workspace, String id, String json) {
    final Set<String> ids = <String>{id};
    final List<String> unread = <String>[json];
    while (unread.isNotEmpty) {
      final Set<(WorkspaceDocKind, String)> named = _namedIn(
        unread.removeLast(),
      );
      if (named.isEmpty) continue;
      for (final WorkspaceDoc document in workspace.docs) {
        if (named.contains((
              document.kind,
              document.runtimeId ?? document.title,
            )) &&
            ids.add(document.id)) {
          unread.add(document.json);
        }
      }
    }
    return BehaviorReach._(ids);
  }

  final Set<String> _ids;

  bool contains(WorkspaceDoc document) => _ids.contains(document.id);

  static Set<(WorkspaceDocKind, String)> _namedIn(String json) {
    final Set<(WorkspaceDocKind, String)> named =
        <(WorkspaceDocKind, String)>{};
    void read(Object? value) {
      if (value is List<Object?>) return value.forEach(read);
      if (value is! Map<String, Object?>) return;
      for (final MapEntry<String, Object?> it in value.entries) {
        if (it.value case final String name) {
          for (final WorkspaceDocKind kind in _kindsOf(it.key, value)) {
            named.add((kind, name));
          }
        } else {
          read(it.value);
        }
      }
    }

    try {
      read(jsonDecode(json));
    } on FormatException {
      // Somebody types; what it named before comes back with the next letter.
    }
    return named;
  }

  static List<WorkspaceDocKind> _kindsOf(
    String key,
    Map<String, Object?> holder,
  ) => switch (key) {
    // A click in an inventory names it as a menu.
    'menu' || 'target' => const <WorkspaceDocKind>[
      WorkspaceDocKind.menu,
      WorkspaceDocKind.inventory,
    ],
    'surface' => const <WorkspaceDocKind>[WorkspaceDocKind.surface],
    'id' when holder['type'] == 'inventory' => const <WorkspaceDocKind>[
      WorkspaceDocKind.inventory,
    ],
    _ => const <WorkspaceDocKind>[],
  };
}
