import '../model/gloss_tab_layout.dart';
import 'gloss_show.dart';
import 'preview_expr.dart';
import 'tablist_selection.dart';
import 'tablist_skins.dart';

final class GlossTabPreviewCell {
  const GlossTabPreviewCell(
    this.text,
    this.ping, {
    required this.face,
    this.hat = true,
    this.skin,
    this.slot,
    this.section,
  });
  final String text;

  /// In milliseconds. Below 0 there is no connection.
  final int ping;

  /// The skin that the client picks when there is no other.
  final String face;
  final bool hat;

  /// The skin of the document that it wears.
  final String? skin;

  /// What filled the cell: the place of a fixed cell or of a section in the
  /// layout.
  final int? slot;
  final int? section;
}

final class GlossTabPreviewPlayer {
  const GlossTabPreviewPlayer({
    required this.name,
    required this.cell,
    required this.scope,
    this.group = '',
    this.order = 0,
    this.npc = false,
    this.visible = true,
    this.place = 0,
  });
  final String name;
  final String group;
  final GlossTabPreviewCell cell;
  final PExprScope scope;

  /// See [glossTabListOrder].
  final int order;
  final bool npc;
  final bool visible;

  /// Decides between two players of one name, as their ids do on the server.
  final int place;
}

/// `TablistSortService.listOrder`: the client gets whole numbers.
int glossTabListOrder(double weight) =>
    weight.isNaN ? 0 : (weight + .5).clamp(-2147483648, 2147483647).floor();

GlossTabPresentation? glossResolveTabLayout(
  GlossTabLayout? layout,
  PExprScope scope, {
  int nowMs = 0,
  Object? documentShow,
}) {
  if (!glossShowMatches(documentShow, scope: scope, nowMs: nowMs) ||
      layout == null ||
      !layout.enabled ||
      !glossShowMatches(layout.show, scope: scope, nowMs: nowMs)) {
    return null;
  }
  final List<GlossTabLayoutVariant> variants =
      List<GlossTabLayoutVariant>.of(layout.variants)
        ..sort((GlossTabLayoutVariant a, GlossTabLayoutVariant b) {
          final int priority = b.priority.compareTo(a.priority);
          return priority != 0 ? priority : a.id.compareTo(b.id);
        });
  for (final GlossTabLayoutVariant variant in variants) {
    if (glossShowMatches(variant.when, scope: scope, nowMs: nowMs)) {
      return variant.presentation;
    }
  }
  return layout;
}

List<GlossTabPreviewCell> glossTabLayoutCells(
  GlossTabPresentation layout,
  List<GlossTabPreviewPlayer> players, {
  PExprScope? viewerScope,
  int nowMs = 0,
}) {
  if (layout.entries < 1 || layout.entries > 80) {
    return const <GlossTabPreviewCell>[];
  }
  final int rows = layout.rows;
  final List<GlossTabPreviewCell> cells = <GlossTabPreviewCell>[
    for (int index = 0; index < layout.entries; index++)
      GlossTabPreviewCell('', 0, face: cellSkinOf(index)),
  ];
  bool inside(int column, int row) =>
      column >= 0 &&
      column < layout.columns &&
      row >= 0 &&
      row < rows &&
      column * rows + row < cells.length;
  for (final (int index, GlossTabSlot slot) in layout.slots.indexed) {
    if (!inside(slot.column, slot.row)) continue;
    final int at = slot.column * rows + slot.row;
    cells[at] = GlossTabPreviewCell(
      _text(slot.text, viewerScope),
      (slot.ping ?? 0).clamp(-1, 10000),
      face: cells[at].face,
      hat: slot.hat,
      skin: slot.skin,
      slot: index,
    );
  }
  for (final (int place, GlossTabSection section) in layout.sections.indexed) {
    final List<int> indexes = <int>[
      for (
        int column = section.column.clamp(0, 4);
        column < (section.column + section.columns).clamp(0, 4);
        column++
      )
        for (
          int row = section.row.clamp(0, 20);
          row < (section.row + section.rows).clamp(0, 20);
          row++
        )
          if (inside(column, row)) column * rows + row,
    ];
    if (indexes.isEmpty) continue;
    final List<GlossTabPreviewPlayer> selected = <GlossTabPreviewPlayer>[
      for (final GlossTabPreviewPlayer player in players)
        if (player.visible &&
            (!player.npc || section.includeNpcs) &&
            glossShowMatches(section.filter, scope: player.scope, nowMs: nowMs))
          player,
    ];
    final Map<GlossTabPreviewPlayer, List<Object>> keys =
        <GlossTabPreviewPlayer, List<Object>>{};
    for (final GlossTabPreviewPlayer player in selected) {
      keys[player] = <Object>[
        for (final GlossTabSortKey key in section.sort) _key(key, player.scope),
      ];
    }
    selected.sort((GlossTabPreviewPlayer a, GlossTabPreviewPlayer b) {
      for (int index = 0; index < section.sort.length; index++) {
        final GlossTabSortKey key = section.sort[index];
        final Object left = keys[a]![index];
        final Object right = keys[b]![index];
        final int result = key.type.toLowerCase() == 'number'
            ? (left as double).compareTo(right as double)
            : (left as String).compareTo(right as String);
        if (result != 0) {
          return key.direction.toLowerCase() == 'descending' ? -result : result;
        }
      }
      final int weight = section.sort.isEmpty ? b.order.compareTo(a.order) : 0;
      if (weight != 0) return weight;
      final int name = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return name != 0 ? name : a.place.compareTo(b.place);
    });
    final bool count =
        section.overflow.toLowerCase() == 'count' &&
        selected.length > indexes.length;
    final int shown = count
        ? indexes.length - 1
        : selected.length.clamp(0, indexes.length);
    for (int index = 0; index < indexes.length; index++) {
      if (index < shown) {
        final GlossTabPreviewPlayer player = selected[index];
        final String raw = section.format == null
            ? player.cell.text
            : glossTablistSubstituteTokens(
                section.format!,
                player.name,
                player.group,
              );
        cells[indexes[index]] = GlossTabPreviewCell(
          _text(raw, player.scope),
          player.cell.ping,
          face: section.skin == null
              ? player.cell.face
              : cells[indexes[index]].face,
          hat: section.hat,
          skin: section.skin,
          section: place,
        );
      } else if (count && index == indexes.length - 1) {
        cells[indexes[index]] = GlossTabPreviewCell(
          _text(
            section.overflowFormat.replaceAll(
              '{count}',
              '${selected.length - shown}',
            ),
            viewerScope,
          ),
          0,
          face: cells[indexes[index]].face,
          hat: false,
          section: place,
        );
      } else {
        cells[indexes[index]] = GlossTabPreviewCell(
          '',
          0,
          face: cells[indexes[index]].face,
          hat: false,
          section: place,
        );
      }
    }
  }
  return cells;
}

Object _key(GlossTabSortKey key, PExprScope scope) {
  try {
    final PExpr expression = parsePreviewExpr(key.expression);
    return key.type.toLowerCase() == 'number'
        ? evalNumber(expression, scope)
        : evalString(expression, scope);
  } on PExprException {
    return key.type.toLowerCase() == 'number' ? 0.0 : '';
  }
}

String _text(String raw, PExprScope? scope) {
  if (scope == null) return raw;
  return raw.replaceAllMapped(RegExp(r'\{\{(.*?)\}\}', dotAll: true), (
    Match match,
  ) {
    try {
      return evalString(parsePreviewExpr(match.group(1)!.trim()), scope);
    } on PExprException {
      return match.group(0)!;
    }
  });
}
