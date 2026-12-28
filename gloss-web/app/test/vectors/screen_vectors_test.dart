/// The number of a sidebar row, and what a surface can choose from.
library;

import 'package:gloss_editor/kinds/scoreboard/board_score.dart';
import 'package:gloss_editor/kinds/scoreboard/game_text.dart';
import 'package:gloss_editor/logic/mc_text.dart';
import 'package:gloss_editor/logic/scoreboard_layout.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/property/property_context.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../hud/hud_screen.dart';
import '../support/screen_driver.dart';
import 'cases.dart';

void main() {
  late GameText text;
  setUpAll(() async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.scoreboard,
      <String, Object?>{
        'schemaVersion': 2,
        'revision': 1,
        'select': <String, Object?>{'priority': 0, 'when': 'true'},
        'presentation': <String, Object?>{'title': 'A', 'lines': <Object?>[]},
      },
    );
    text = GameText(
      PartContext.document(screen.session, screen.session.open!),
      0,
    );
  });

  vectors('board-score', (VectorCase row) {
    final HudLine? line = boardScore(
      text,
      GlossScoreFormat.of(row['format']! as String)!,
      row['value'] as String? ?? '',
      7,
    );
    final VectorCase score = objectOf(row['score']);
    final List<Object?>? written = score['text'] as List<Object?>?;
    if (score['number'] == true) {
      expect(line!.plain, '7');
      expect(line.runs.single.color, _color(score['color']));
    } else if (written == null) {
      expect(line, isNull);
    } else {
      expect(
        <(String, int, bool)>[
          for (final HudRun run in line!.runs) (run.text, run.color, run.bold),
        ],
        <(String, int, bool)>[
          for (final VectorCase run in rowsOf(written))
            (
              run['text']! as String,
              _color(run['color']),
              (run['formats']! as String).contains('B'),
            ),
        ],
      );
    }
  });

  vectors('surface-choices', (VectorCase row) {
    expect(glossSurfaceColors, row['colors']);
    expect(glossSurfaceStyles, row['styles']);
    expect(glossSurfaceTriggers, row['triggers']);
    expect(glossSurfaceDefaultFadeInTicks, row['fadeInTicks']);
    expect(glossSurfaceDefaultStayTicks, row['stayTicks']);
    expect(glossSurfaceDefaultFadeOutTicks, row['fadeOutTicks']);
  });
}

int _color(Object? hex) =>
    hex is String ? int.parse(hex.substring(1), radix: 16) : mcDefaultTextColor;
