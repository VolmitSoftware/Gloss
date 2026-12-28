import '../../logic/presentation_variants.dart';
import '../../model/gloss_hologram.dart';
import '../../model/gloss_presentation_variant.dart';
import '../../model/json_codec.dart';
import '../../property/json_path.dart';
import '../scoreboard/game_text.dart';

/// A hologram as the sample sees it: with the values of one look, the lines of
/// one page, and only the lines that show.
final class ShownHologram {
  const ShownHologram._(
    this.doc, {
    this.look,
    this.page,
    this.pages = const <String>[],
    this.lines = const <JsonPath>[],
    this.isHidden = false,
  });

  /// Without looks, pages and conditions.
  final GlossHologramDoc doc;

  /// Null for Default.
  final String? look;

  /// Null while the hologram has no pages, or none of them shows.
  final String? page;

  /// The pages whose condition holds, which is what a player turns through.
  final List<String> pages;

  /// Where in the document each line of [doc] stands.
  final List<JsonPath> lines;

  /// Whether the show condition of the document does not hold.
  final bool isHidden;

  /// [look] and [page] are keys of the parts that are open in Properties; they
  /// show whatever their condition says. [turned] is the page that the player
  /// has turned to; without it he is on the first one.
  static ShownHologram of(
    GlossHologramDoc doc,
    GameText text, {
    String? look,
    String? page,
    String? turned,
  }) {
    final GlossPresentationVariant? chosen = look == null
        ? _byCondition(doc.variants, text)
        : _byKey(doc.variants, look);
    final Map<String, Object?> json = <String, Object?>{
      ...doc.toJson(),
      ...?chosen?.presentation,
      'variants': <Object?>[],
    };
    final List<Object?> pages = huiReadList(doc.extras['pages']);
    final List<(int, Map<String, Object?>)> visible =
        <(int, Map<String, Object?>)>[
          for (final (int index, Object? raw) in pages.indexed)
            if (raw is Map<String, Object?> && text.shows(raw['show']))
              (index, raw),
        ];
    final (int, Map<String, Object?>)? shown = page != null
        ? _openPage(pages, page)
        : visible
                  .where(
                    ((int, Map<String, Object?>) it) => _idOf(it) == turned,
                  )
                  .firstOrNull ??
              visible.firstOrNull;
    final bool ownLines = chosen?.presentation.containsKey('lines') ?? false;
    final bool paged = pages.isNotEmpty && (page != null || !ownLines);
    if (paged) json['lines'] = shown?.$2['lines'];
    final JsonPath list = JsonPath(
      paged
          ? 'pages[${shown?.$1 ?? 0}].lines'
          : ownLines
          ? 'variants[${doc.variants.indexOf(chosen!)}].presentation.lines'
          : 'lines',
    );
    final List<(int, Object?)> lines = <(int, Object?)>[
      for (final (int at, Object? line) in huiReadList(json['lines']).indexed)
        if (line is! Map || text.shows(line['show'])) (at, line),
    ];
    json
      ..remove('pages')
      ..remove('show')
      ..['lines'] = <Object?>[for (final (int _, Object? line) in lines) line];
    return ShownHologram._(
      GlossHologramDoc.fromJson(json),
      look: chosen == null ? null : _nameOf(chosen, doc.variants),
      page: shown == null ? null : _idOf(shown),
      pages: <String>[
        for (final (int, Map<String, Object?>) it in visible) _idOf(it),
      ],
      lines: <JsonPath>[
        for (final (int at, Object? _) in lines)
          list.join(JsonPath.of(<Object>[at])),
      ],
      isHidden: !text.shows(doc.extras['show']),
    );
  }

  static GlossPresentationVariant? _byCondition(
    List<GlossPresentationVariant> looks,
    GameText text,
  ) {
    for (final GlossPresentationVariant look in looks) {
      // Notes whether the answer changes with the time.
      text.shows(look.when);
    }
    return resolvePresentationVariant(
      looks,
      scope: text.person,
      nowMs: text.ms,
    );
  }

  static GlossPresentationVariant? _byKey(
    List<GlossPresentationVariant> looks,
    String key,
  ) {
    final int at = DrawnLook.indexOf(<String>[
      for (final GlossPresentationVariant look in looks) look.id,
    ], key);
    return at < 0 ? null : looks[at];
  }

  static String _nameOf(
    GlossPresentationVariant look,
    List<GlossPresentationVariant> looks,
  ) => look.id.isEmpty ? '${looks.indexOf(look) + 1}' : look.id;

  static String _idOf((int, Map<String, Object?>) page) => switch (page) {
    (_, {'id': final String id}) when id.isNotEmpty => id,
    (final int index, _) => '${index + 1}',
  };

  static (int, Map<String, Object?>)? _openPage(
    List<Object?> pages,
    String key,
  ) {
    final int at = DrawnLook.indexOf(<String>[
      for (final Object? page in pages)
        switch (page) {
          {'id': final String id} => id,
          _ => '',
        },
    ], key);
    return at >= 0 && pages[at] is Map<String, Object?>
        ? (at, pages[at]! as Map<String, Object?>)
        : null;
  }
}
