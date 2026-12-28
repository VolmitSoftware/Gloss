import 'dart:convert';

import '../../doctype/doctype.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart';

/// Where a text reaches the player.
enum StringPlace { chat, title, actionBar, bossBar, sidebar, tab, world }

/// The first text of a workspace that asks for an entry with `lang()`.
typedef StringUse = ({
  StringPlace place,
  String text,

  /// The line under a title.
  String? subtitle,

  /// The name of its document.
  String document,
});

final class StringUses {
  StringUses._(this._made, this.byKey);

  static final Expando<StringUses> _known = Expando<StringUses>();
  static final RegExp _lang = RegExp(r'''\blang\(\s*(?:'([^']*)'|"([^"]*)")''');

  final List<String> _made;
  final Map<String, StringUse> byKey;

  static Map<String, StringUse> of(EditorStore store) {
    final List<WorkspaceDoc> docs = <WorkspaceDoc>[
      for (final WorkspaceDoc doc in store.workspace.docs)
        if (doc.kind != DocumentTypes.strings.kind &&
            doc.json.contains('lang('))
          doc,
    ];
    final List<String> made = <String>[
      for (final WorkspaceDoc doc in docs) ...<String>[doc.title, doc.json],
    ];
    final StringUses? before = _known[store];
    if (before != null &&
        before._made.length == made.length &&
        made.indexed.every(
          ((int, String) it) => before._made[it.$1] == it.$2,
        )) {
      return before.byKey;
    }
    final Map<String, StringUse> uses = <String, StringUse>{};
    for (final WorkspaceDoc doc in docs) {
      final Object? json;
      try {
        json = jsonDecode(doc.json);
      } on FormatException {
        continue;
      }
      _walk(json, _placeOf(doc.kind, json), doc.title, uses);
    }
    _known[store] = StringUses._(made, uses);
    return uses;
  }

  static StringPlace _placeOf(WorkspaceDocKind kind, Object? json) =>
      switch (kind) {
        WorkspaceDocKind.surface => switch (json) {
          <String, Object?>{'surface': 'title'} => StringPlace.title,
          <String, Object?>{'surface': 'bossbar'} => StringPlace.bossBar,
          _ => StringPlace.actionBar,
        },
        WorkspaceDocKind.scoreboard => StringPlace.sidebar,
        WorkspaceDocKind.tablist => StringPlace.tab,
        WorkspaceDocKind.behavior ||
        WorkspaceDocKind.channel ||
        WorkspaceDocKind.connections ||
        WorkspaceDocKind.inventory ||
        WorkspaceDocKind.motd => StringPlace.chat,
        _ => StringPlace.world,
      };

  static void _walk(
    Object? node,
    StringPlace place,
    String document,
    Map<String, StringUse> uses, {
    Map<String, Object?>? title,
  }) {
    switch (node) {
      case final List<Object?> list:
        for (final Object? each in list) {
          _walk(each, place, document, uses);
        }
      case final Map<String, Object?> map:
        final StringPlace here = switch (map['type']) {
          'message' || 'broadcast' => StringPlace.chat,
          'title' => StringPlace.title,
          'actionbar' => StringPlace.actionBar,
          'bossbar' => StringPlace.bossBar,
          _ => place,
        };
        for (final Object? value in map.values) {
          _walk(
            value,
            here,
            document,
            uses,
            title: here == StringPlace.title ? map : null,
          );
        }
      // Without braces it is a condition.
      case final String text when text.contains('{{'):
        final StringUse use = (
          place: place,
          text: switch (title?['title']) {
            final String above => above,
            _ => text,
          },
          subtitle: switch (title?['subtitle']) {
            final String below => below,
            _ => null,
          },
          document: document,
        );
        for (final RegExpMatch match in _lang.allMatches(text)) {
          uses.putIfAbsent(match.group(1) ?? match.group(2)!, () => use);
        }
    }
  }
}
