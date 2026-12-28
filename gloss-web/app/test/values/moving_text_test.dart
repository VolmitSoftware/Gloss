import 'package:arcane_ui/arcane_ui.dart' show CaretText;
import 'package:gloss_editor/logic/gloss_text.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/rows/text_rows.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/moving_texts.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

void main() {
  group('A text that moves', () {
    for (final MovingText each in movingTexts) {
      test('${each.name} runs without a fault', () {
        final Set<String> seen = <String>{};
        for (int ms = 0; ms < 12000; ms += 50) {
          final GlossLineRender line = renderGlossLine(
            each.around(),
            nowMs: ms,
          );
          expect(line.expressionErrors, isEmpty);
          expect(line.isAnimated, isTrue);
          seen.add(line.renderedText);
        }
        expect(seen.length, greaterThan(1));
      });
    }

    test('takes the words that are selected', () {
      final MovingText wave = movingTexts.last;
      expect(wave.name, 'wave');
      expect(
        wave.into(const CaretText('Our Shop', anchor: 4, caret: 8)).text,
        startsWith("Our {{wave('Shop',"),
      );
    });

    test('stands behind words that no function can hold', () {
      final MovingText wave = movingTexts.last;
      for (final String text in <String>["It's", '&aShop', '{{a}}', '<b>x']) {
        final String next = wave
            .into(CaretText(text, anchor: 0, caret: text.length))
            .text;
        expect(next, startsWith("$text{{wave('Wave',"));
      }
    });

    test('has a number instead of words for the odometer', () {
      final MovingText odometer = movingTexts.firstWhere(
        (MovingText each) => each.name == 'odometer',
      );
      expect(
        odometer.into(const CaretText('Shop', anchor: 0, caret: 4)).text,
        startsWith('Shop{{odometer(0, '),
      );
    });
  });

  test('Insert puts a moving text into the field', () async {
    final ScreenDriver screen = await openRows(
      WorkspaceDocKind.marker,
      const <RowSpec>[
        TextRow(JsonPath('label'), Words('Label'), preview: true),
      ],
      json: <String, Object?>{'label': 'Shop'},
    );
    await screen.focus('Label');
    screen.page.press('Mod+a');
    await screen.settle();
    await screen.press('Insert');
    await screen.press('typewriter');
    expect(screen.value('label'), startsWith("{{typewriter('Shop', "));
    await screen.undo();
    expect(screen.value('label'), 'Shop');
  });
}
