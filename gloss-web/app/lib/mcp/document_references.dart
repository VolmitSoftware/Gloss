/// Which documents name which: by an action, by a key that says what it names,
/// or in the middle of a text.
library;

import 'package:mcp_link/mcp_link.dart';

import '../doctype/doctype.dart';
import '../state/workspace.dart';

/// A document by what names it. [file] is null while the server has not sent
/// it, and for a flow map without a world panel.
typedef NamedDocument = ({
  WorkspaceDocKind kind,
  String id,
  String path,
  Json? file,
});

/// A place in a document that names another one.
typedef NamingPlace = ({NamedDocument document, List<Object> at});

final class DocumentReferences {
  DocumentReferences(this._documents) {
    for (final NamedDocument each in _documents) {
      _put(each.kind, each.id, each);
      if (each.kind == DocumentTypes.glyph.kind) _putGlyphs(each);
      if (each.kind == DocumentTypes.strings.kind) _strings.add(each);
      if (each.kind == DocumentTypes.presets.kind) _presets.add(each);
      if (each.kind == DocumentTypes.emoji.kind) _putEmoji(each);
    }
  }

  final List<NamedDocument> _documents;
  final Map<(WorkspaceDocKind, String), List<NamedDocument>> _byId =
      <(WorkspaceDocKind, String), List<NamedDocument>>{};
  final Map<String, List<NamedDocument>> _glyphs =
      <String, List<NamedDocument>>{};
  final Map<String, List<NamedDocument>> _triggers =
      <String, List<NamedDocument>>{};
  final List<NamedDocument> _strings = <NamedDocument>[];
  final List<NamedDocument> _presets = <NamedDocument>[];

  void _put(WorkspaceDocKind kind, String id, NamedDocument document) =>
      (_byId[(kind, id.toLowerCase())] ??= <NamedDocument>[]).add(document);

  void _putGlyphs(NamedDocument document) {
    for (final String list in const <String>['glyphs', 'overlays']) {
      if (document.file?[list] case final List<Object?> entries) {
        for (final Object? entry in entries) {
          if (entry case <String, Object?>{'id': final String id}) {
            (_glyphs[id] ??= <NamedDocument>[]).add(document);
          }
        }
      }
    }
  }

  void _putEmoji(NamedDocument document) {
    for (final String token in <String>{
      ':${document.id}:',
      if (document.file?['trigger'] case final String trigger
          when trigger.length > 1)
        trigger,
    }) {
      (_triggers[token] ??= <NamedDocument>[]).add(document);
    }
  }

  List<NamedDocument> _of(WorkspaceDocKind kind, String id) =>
      _byId[(kind, id.toLowerCase())] ?? const <NamedDocument>[];

  /// The documents that [document] names.
  List<({NamedDocument named, List<Object> at})> usesOf(
    NamedDocument document,
  ) {
    final List<({NamedDocument named, List<Object> at})> found =
        <({NamedDocument named, List<Object> at})>[];
    _walk(document.file, const <Object>[], null, (
      String text,
      List<Object> at,
      Json? holder,
    ) {
      for (final NamedDocument named in <NamedDocument>{
        ..._keyed(document.kind, text, at, holder),
        ..._inText(document, text),
      }) {
        if (named.path != document.path) found.add((named: named, at: at));
      }
    });
    return found;
  }

  /// The places that name [document].
  List<NamingPlace> usersOf(NamedDocument document) => <NamingPlace>[
    for (final NamedDocument each in _documents)
      if (each.path != document.path)
        for (final ({NamedDocument named, List<Object> at}) use in usesOf(each))
          if (use.named.path == document.path) (document: each, at: use.at),
  ];

  static void _walk(
    Object? value,
    List<Object> at,
    Json? holder,
    void Function(String text, List<Object> at, Json? holder) take,
  ) {
    switch (value) {
      case final Json map:
        for (final MapEntry<String, Object?> each in map.entries) {
          _walk(each.value, <Object>[...at, each.key], map, take);
        }
      case final List<Object?> list:
        for (final (int index, Object? each) in list.indexed) {
          _walk(each, <Object>[...at, index], null, take);
        }
      case final String text:
        take(text, at, holder);
      default:
    }
  }

  List<NamedDocument> _keyed(
    WorkspaceDocKind kind,
    String text,
    List<Object> at,
    Json? holder,
  ) => switch ((holder?['type'], at.last)) {
    ('navigate', 'target') when !_inside.contains(holder?['mode']) => _of(
      DocumentTypes.menu.kind,
      text,
    ),
    ('surface', 'surface') => _of(DocumentTypes.surface.kind, text),
    ('inventory', 'id') => _of(DocumentTypes.inventory.kind, text),
    (_, 'preset') when at.length == 1 => _presets,
    (_, 'rootMenuId') when kind == DocumentTypes.panel.kind => _of(
      DocumentTypes.menu.kind,
      text,
    ),
    (_, 'menu') when kind == DocumentTypes.behavior.kind && at.first == 'on' =>
      _of(
        holder?['trigger'] == 'inventory_click'
            ? DocumentTypes.inventory.kind
            : DocumentTypes.menu.kind,
        text,
      ),
    (_, 'emoji') when kind == DocumentTypes.glyph.kind => _of(
      DocumentTypes.emoji.kind,
      text,
    ),
    _ => const <NamedDocument>[],
  };

  /// These go to another page, or back, and not to a menu.
  static const Set<String> _inside = <String>{'page', 'back', 'home'};

  static final RegExp _animation = RegExp(r'\|animation\.([^|]+)\|');
  static final RegExp _leaderboard = RegExp(
    r'\bleaderboard\.([a-z0-9_/-]+)',
    caseSensitive: false,
  );
  static final RegExp _string = RegExp(
    r'''\blang\(\s*(?:'([^']*)'|"([^"]*)")''',
  );
  static final RegExp _glyph = RegExp(
    r'''\b(?:glyph|overlay|meter)\(\s*(?:'([^']*)'|"([^"]*)")''',
  );

  Iterable<NamedDocument> _inText(NamedDocument from, String text) sync* {
    for (final RegExpMatch each in _animation.allMatches(text)) {
      yield* _of(DocumentTypes.animation.kind, each[1]!);
    }
    for (final RegExpMatch each in _leaderboard.allMatches(text)) {
      yield* _of(DocumentTypes.leaderboard.kind, each[1]!);
    }
    for (final RegExpMatch each in _string.allMatches(text)) {
      final String key = each[1] ?? each[2]!;
      yield* _strings.where((NamedDocument it) => _hasEntry(it, key));
    }
    for (final RegExpMatch each in _glyph.allMatches(text)) {
      yield* _glyphs[each[1] ?? each[2]!] ?? const <NamedDocument>[];
    }
    if (from.kind == DocumentTypes.emoji.kind) return;
    for (final MapEntry<String, List<NamedDocument>> each
        in _triggers.entries) {
      if (text.contains(each.key)) yield* each.value;
    }
  }

  static bool _hasEntry(NamedDocument strings, String key) =>
      switch (strings.file?['entries']) {
        final Json entries => entries.containsKey(key),
        _ => false,
      };
}
