library;

import 'scoreboard_selection.dart';
import '../model/gloss_scoreboard.dart';
import '../model/json_codec.dart';
import 'gloss_show.dart';

/// A page whose turn comes, in ticks from the start of the round.
typedef GlossScoreboardTurn = ({
  int start,
  int duration,
  Map<Object?, Object?> page,
});

/// The pages that take turns for this viewer. The round starts again after the
/// last one.
List<GlossScoreboardTurn> glossScoreboardTurns(
  GlossScoreboardPresentation presentation,
  GlossConditionContext context,
  int nowMs,
) {
  final List<GlossScoreboardTurn> turns = <GlossScoreboardTurn>[];
  int start = 0;
  for (final Object? page in _list(_layout(presentation)['pages']).take(64)) {
    if (page is! Map ||
        !glossShowMatches(page['show'], scope: context, nowMs: nowMs)) {
      continue;
    }
    final Object? ticks = page['durationTicks'];
    final int duration = ticks is num ? ticks.toInt().clamp(1, 72000) : 100;
    turns.add((start: start, duration: duration, page: page));
    start += duration;
  }
  return turns;
}

int glossScoreboardRound(List<GlossScoreboardTurn> turns) =>
    turns.isEmpty ? 0 : turns.last.start + turns.last.duration;

/// Whether the plugin refuses the board, because it has more than 15 rows and
/// may not cut them off. Hidden rows count too.
bool glossScoreboardIsRefused(GlossScoreboardPresentation presentation) {
  final Map<Object?, Object?> layout = _layout(presentation);
  if (layout['overflow'] != 'error') return false;
  final Object? sections = layout['sections'];
  int count(List<GlossScoreboardLine> rows, Set<String> path) {
    int all = 0;
    for (final GlossScoreboardLine row in rows) {
      final String? section = row.section;
      if (section == null) {
        all++;
      } else if (sections is Map && path.add(section)) {
        all += count(_rows(sections[section]), path);
        path.remove(section);
      }
    }
    return all;
  }

  return <List<GlossScoreboardLine>>[
    presentation.lines,
    for (final Object? page in _list(layout['pages']))
      if (page is Map) _rows(page['lines']),
  ].any(
    (List<GlossScoreboardLine> rows) =>
        count(rows, <String>{}) > glossBoardMaxLines,
  );
}

/// How often the server reads a part of the board, or null for its own rule.
int? glossScoreboardRefresh(
  GlossScoreboardPresentation presentation,
  String part,
) => switch (_layout(presentation)['refresh']) {
  final Map<Object?, Object?> refresh => switch (refresh[part]) {
    final num ticks => ticks.toInt().clamp(1, 72000),
    _ => null,
  },
  _ => null,
};

GlossScoreboardPresentation glossResolveScoreboardLayout(
  GlossScoreboardPresentation presentation,
  GlossConditionContext context,
  int nowMs,
) {
  List<GlossScoreboardLine> rows = presentation.lines;
  String title = presentation.title;
  final List<GlossScoreboardTurn> turns = glossScoreboardTurns(
    presentation,
    context,
    nowMs,
  );
  if (turns.isNotEmpty) {
    final int tick = (nowMs ~/ 50) % glossScoreboardRound(turns);
    final Map<Object?, Object?> page = turns
        .lastWhere((GlossScoreboardTurn turn) => turn.start <= tick)
        .page;
    if (page['title'] case final String own) title = own;
    rows = _rows(page['lines']);
  }
  final Object? sections = _layout(presentation)['sections'];
  final List<GlossScoreboardLine> expanded = <GlossScoreboardLine>[];
  _expand(
    rows,
    sections is Map ? sections : const <Object?, Object?>{},
    context,
    nowMs,
    <String>{},
    expanded,
  );
  return GlossScoreboardPresentation(
    title: title,
    lines: expanded,
    hideNumbers: presentation.hideNumbers,
  );
}

Map<Object?, Object?> _layout(GlossScoreboardPresentation presentation) =>
    switch (presentation.extras['layout']) {
      final Map<Object?, Object?> layout => layout,
      _ => const <Object?, Object?>{},
    };

List<Object?> _list(Object? value) =>
    value is List<Object?> ? value : const <Object?>[];

/// How the number of a row is written.
enum GlossScoreFormat {
  /// The client's own, in red.
  plain,
  blank,
  fixed,
  styled,
  number;

  static GlossScoreFormat? of(String? name) =>
      switch (name?.trim().toLowerCase()) {
        'blank' => blank,
        'fixed' => fixed,
        'styled' => styled,
        'number' => number,
        _ => null,
      };
}

GlossScoreFormat glossScoreboardFormat(
  GlossScoreboardLine line, {
  required bool hideNumbers,
}) =>
    GlossScoreFormat.of(line.format) ??
    ((line.value ?? '').isNotEmpty
        ? GlossScoreFormat.fixed
        : hideNumbers
        ? GlossScoreFormat.blank
        : GlossScoreFormat.plain);

List<GlossScoreboardLine> _rows(Object? raw) {
  final List<GlossScoreboardLine> rows = <GlossScoreboardLine>[];
  if (raw is! List) return rows;
  for (final (int index, Object? row) in raw.take(256).indexed) {
    try {
      rows.add(GlossScoreboardLine.fromJson(row, 'lines[$index]'));
    } on HuiFormatException {
      continue;
    }
  }
  return rows;
}

void _expand(
  List<GlossScoreboardLine> rows,
  Map<Object?, Object?> sections,
  GlossConditionContext context,
  int nowMs,
  Set<String> path,
  List<GlossScoreboardLine> expanded,
) {
  for (final GlossScoreboardLine row in rows) {
    if (expanded.length >= 256) return;
    if (!glossShowMatches(row.show, scope: context, nowMs: nowMs)) continue;
    final String? section = row.section;
    if (section == null) {
      expanded.add(row);
    } else if (path.add(section)) {
      _expand(
        _rows(sections[section]),
        sections,
        context,
        nowMs,
        path,
        expanded,
      );
      path.remove(section);
    }
  }
}
