import '../../l10n/hui_localizations.dart';
import '../../logic/tablist_layout_preview.dart';
import '../../logic/tablist_selection.dart';
import '../../model/gloss_tab_layout.dart';
import '../../model/gloss_tablist.dart';
import '../../property/json_path.dart';
import '../../property/specs.dart';
import '../../stage/hud/hud_text.dart';
import '../../stage/hud/parts/tab_list.dart';
import '../scoreboard/game_text.dart';
import 'tablist_players.dart';

/// The list behind the Tab key as [doc] makes it for the person of [text]. Null
/// while it does not show, and the client then has its own (`TabPlayer.plain`).
HudTab? tabOf(
  GlossTablistDoc doc,
  GameText text, {
  List<TabPlayer>? players,
  Object? id,
}) {
  if (!text.shows(doc.extras['show'])) return null;
  final TabPicture picture = TabPicture(doc, players: players);
  final TabHeader around = picture.around(text);
  return HudTab(
    picture.names(text).cells,
    header: around.header,
    footer: around.footer,
    id: id,
  );
}

/// The texts over and under the list, null where there is none.
typedef TabHeader = ({DrawnLook? look, HudLine? header, HudLine? footer});

/// What stands in the list, and the looks it came from.
typedef TabNames = ({
  List<HudTabCell> cells,
  bool moves,
  DrawnLook? names,
  DrawnLook? layout,

  /// The layout and its place in the document.
  GlossTabPresentation? grid,
  JsonPath? holder,

  /// A cell has a skin from the network, which is not loaded.
  bool skins,
});

/// The part of the document that filled a cell.
typedef TabPart = ({PartRef ref, bool open});

final class TabPicture {
  const TabPicture(this.doc, {this.players, this.openIn, this.partAt});

  final GlossTablistDoc doc;

  /// In the order of the client. Null for those of the sample.
  final List<TabPlayer>? players;

  /// The look of `headerFooter`, `listNames` or `layout` that is open in
  /// Properties. It shows whatever its condition says.
  final String? Function(String group)? openIn;
  final TabPart? Function(JsonPath place)? partAt;

  // --- header and footer --------------------------------------------------------

  TabHeader around(GameText text) {
    final (DrawnLook, GlossTablistHeaderFooterPresentation)? shown =
        _headerFooter(text);
    HudLine? drawn(String? raw) {
      if (raw == null) return null;
      final HudLine line = HudLine.of(text.line(raw));
      return line.isEmpty ? null : line;
    }

    return (
      look: shown?.$1,
      header: drawn(shown?.$2.header),
      footer: drawn(shown?.$2.footer),
    );
  }

  (DrawnLook, GlossTablistHeaderFooterPresentation)? _headerFooter(
    GameText text,
  ) {
    final List<GlossTablistHeaderFooterVariant> looks =
        doc.headerFooter.variants;
    final String? open = openIn?.call('headerFooter');
    if (open != null) {
      final int at = DrawnLook.indexOf(<String>[
        for (final GlossTablistHeaderFooterVariant look in looks) look.id,
      ], open);
      return (
        DrawnLook(at < 0 ? LookSpec.defaultKey : open, open: true),
        at < 0 ? doc.headerFooter.presentation : looks[at].presentation,
      );
    }
    if (!doc.headerFooter.enabled ||
        !text.shows(doc.headerFooter.extras['show'])) {
      return null;
    }
    return (
      DrawnLook(
        glossResolveTablistHeaderFooterVariantId(doc, text.person) ??
            LookSpec.defaultKey,
        open: false,
      ),
      glossResolveTablistHeaderFooter(doc, text.person),
    );
  }

  // --- the cells ------------------------------------------------------------------

  TabNames names(GameText text) {
    if (_followsTheClock) text.moves = true;
    final List<GlossTabPreviewPlayer> listed = <GlossTabPreviewPlayer>[
      for (final TabPlayer player
          in players ??
              TabPlayer.sorted(doc.extras['sort'], text.context.session.sample))
        GlossTabPreviewPlayer(
          name: player.name,
          group: player.group,
          order: player.order,
          npc: player.npc,
          scope: player.scope,
          cell: GlossTabPreviewCell(
            _name(player, text),
            player.ping,
            face: player.face,
          ),
        ),
    ];
    final String? openNames = openIn?.call('listNames');
    final DrawnLook? look = openNames == null
        ? null
        : DrawnLook(openNames, open: true);
    final (DrawnLook, GlossTabPresentation, JsonPath)? layout = _layout(text);
    if (layout == null) {
      return (
        cells: <HudTabCell>[
          for (final GlossTabPreviewPlayer player in listed)
            if (!player.npc) _plain(player, text),
        ],
        moves: text.moves,
        names: look,
        layout: null,
        grid: null,
        holder: null,
        skins: false,
      );
    }
    final List<GlossTabPreviewCell> grid = glossTabLayoutCells(
      layout.$2,
      listed,
      viewerScope: text.person,
      nowMs: text.ms,
    );
    return (
      cells: <HudTabCell>[
        for (final GlossTabPreviewCell cell in grid)
          _cell(cell, layout.$3, text),
      ],
      moves: text.moves,
      names: look,
      layout: layout.$1,
      grid: layout.$2,
      holder: layout.$3,
      skins: grid.any(
        (GlossTabPreviewCell cell) => layout.$2.skins.containsKey(cell.skin),
      ),
    );
  }

  /// Plain names go through the old colour codes only.
  static HudTabCell _plain(GlossTabPreviewPlayer player, GameText text) =>
      HudTabCell(
        HudLine.of(
          text.line(
            player.cell.text,
            samples: text.samplesWith(<String, Object>{
              'subject.name': player.name,
            }),
          ),
        ),
        face: player.cell.face,
        ping: player.cell.ping,
      );

  /// A cell of the layout at [place].
  HudTabCell _cell(GlossTabPreviewCell cell, JsonPath place, GameText text) {
    final TabPart? part = switch ((cell.slot, cell.section)) {
      (final int slot, _) => partAt?.call(place.join(JsonPath('slots[$slot]'))),
      (_, final int section) => partAt?.call(
        place.join(JsonPath('sections[$section]')),
      ),
      _ => null,
    };
    final HudLine line = HudLine.of(text.line(cell.text, rich: true));
    return HudTabCell(
      line,
      face: cell.face,
      hat: cell.hat,
      ping: cell.ping,
      id: part?.ref,
      label: part == null ? null : _label(line, part.ref),
      pressed: part?.open,
    );
  }

  static String _label(HudLine line, PartRef part) {
    final String text = line.plain.trim();
    final String name = part.group == 'sections'
        ? '${huiText('Section')} ${part.key}'
        : huiText('Fixed cell {index}', <String, Object?>{
            'index': (int.tryParse(part.key) ?? 0) + 1,
          });
    return text.isEmpty ? name : '$text, $name';
  }

  /// The grid with the look it comes from and its place in the document. Null
  /// where the client makes its own.
  (DrawnLook, GlossTabPresentation, JsonPath)? _layout(GameText text) {
    final GlossTabLayout? layout = doc.layout;
    if (layout == null) return null;
    JsonPath placeOf(int at) => at < 0
        ? const JsonPath('layout')
        : const JsonPath('layout.variants')
              .at(at)
              .join(const JsonPath('presentation'));
    final String? open = openIn?.call('layout');
    if (open != null) {
      final int at = DrawnLook.indexOf(<String>[
        for (final GlossTabLayoutVariant look in layout.variants) look.id,
      ], open);
      return (
        DrawnLook(at < 0 ? LookSpec.defaultKey : open, open: true),
        at < 0 ? layout : layout.variants[at].presentation,
        placeOf(at),
      );
    }
    final GlossTabPresentation? chosen = glossResolveTabLayout(
      layout,
      text.person,
      nowMs: text.ms,
    );
    if (chosen == null) return null;
    final int at = layout.variants.indexWhere(
      (GlossTabLayoutVariant look) => identical(look.presentation, chosen),
    );
    return (
      DrawnLook(
        at < 0 ? LookSpec.defaultKey : layout.variants[at].id,
        open: false,
      ),
      chosen,
      placeOf(at),
    );
  }

  /// The name of [player] as the list writes it: the look that is open, else
  /// the first whose condition holds for the player. A blank one leaves the
  /// name of the game.
  String _name(TabPlayer player, GameText text) {
    final String format;
    final String? open = openIn?.call('listNames');
    if (open != null) {
      final int at = DrawnLook.indexOf(<String>[
        for (final GlossTablistListNameVariant look in doc.listNames.variants)
          look.id,
      ], open);
      format = at < 0
          ? doc.listNames.presentation.format
          : doc.listNames.variants[at].presentation.format;
    } else {
      if (!doc.listNames.enabled ||
          !text.shows(doc.listNames.extras['show'], viewer: player.scope)) {
        return player.name;
      }
      format = glossResolveTablistListName(doc, player.scope).format;
    }
    return format.trim().isEmpty
        ? player.name
        : glossTablistSubstituteTokens(format, player.name, player.group);
  }

  /// Whether a condition can change its answer with the time.
  bool get _followsTheClock {
    bool timed(Object? condition) =>
        condition is String && condition.contains('time.');
    final GlossTabLayout? layout = doc.layout;
    return timed(doc.listNames.extras['show']) ||
        layout != null &&
            layout.enabled &&
            (timed(layout.show) ||
                layout.variants.any(
                  (GlossTabLayoutVariant look) => timed(look.when),
                ) ||
                <GlossTabPresentation>[
                  layout,
                  for (final GlossTabLayoutVariant look in layout.variants)
                    look.presentation,
                ].any(
                  (GlossTabPresentation grid) => grid.sections.any(
                    (GlossTabSection section) => timed(section.filter),
                  ),
                ));
  }
}
