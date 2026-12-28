import 'dart:math' as math;

import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';

/// One row, with the number at its right edge.
typedef HudScore = ({HudLine name, HudLine? score});

/// `Hud.displayScoreboardSidebar`.
final class HudSidebar implements HudPart {
  const HudSidebar(
    this.title,
    this.rows, {
    this.id,
    this.ids = const <int, Object>{},
  });

  final HudLine title;

  /// The client draws the first 15.
  final List<HudScore> rows;

  /// Answers a press anywhere on it.
  final Object? id;

  /// The rows that answer a press of their own.
  final Map<int, Object> ids;

  static const int most = 15;

  int _widthOn(HudSheet sheet) {
    final int spacer = sheet.font.widthOf(': ');
    int width = sheet.font.width(title);
    for (final HudScore row in rows.take(most)) {
      final int score = _scoreWidth(sheet, row);
      width = math.max(
        width,
        sheet.font.width(row.name) + (score > 0 ? spacer + score : 0),
      );
    }
    return width;
  }

  /// How far from the left it begins.
  int leftOn(HudSheet sheet) => sheet.width - _widthOn(sheet) - 5;

  @override
  void lay(HudSheet sheet) {
    final List<HudScore> shown = rows.take(most).toList();
    final int titleWidth = sheet.font.width(title);
    final int width = _widthOn(sheet);
    final int bottom = sheet.height ~/ 2 + shown.length * 9 ~/ 3;
    final int left = sheet.width - width - 3, right = sheet.width - 1;
    final int top = bottom - shown.length * 9;
    final int across = right - left + 2;
    sheet
      ..fill(left - 2, top - 10, across, 9, 0x66000000)
      ..fill(left - 2, top - 1, across, bottom - top + 1, 0x4D000000)
      ..words(
        title,
        left + width ~/ 2 - titleWidth ~/ 2,
        top - 9,
        shadow: false,
      );
    if (id case final Object id) {
      sheet.spot(
        id,
        left - 2,
        top - 10,
        across,
        bottom - top + 10,
        label: title.plain,
      );
    }
    for (final (int i, HudScore row) in shown.indexed) {
      final int y = top + i * 9;
      sheet.words(row.name, left, y, shadow: false);
      if (row.score case final HudLine score) {
        sheet.words(score, right - _scoreWidth(sheet, row), y, shadow: false);
      }
      if (ids[i] case final Object id) {
        sheet.spot(id, left - 2, y, across, 9, label: row.name.plain);
      }
    }
  }

  static int _scoreWidth(HudSheet sheet, HudScore row) =>
      row.score == null ? 0 : sheet.font.width(row.score!);

  @override
  Iterable<String> get spoken => <String>[
    title.plain,
    for (final HudScore row in rows.take(most)) ...<String>[
      row.name.plain,
      ?row.score?.plain,
    ],
  ];
}
