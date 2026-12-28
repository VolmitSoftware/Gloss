import 'dart:math' as math;

import '../../../l10n/hui_localizations.dart';
import '../../slots.dart' show StageCursor;
import '../hud_mark.dart';
import '../hud_text.dart';
import 'chat.dart' show HudTyped, layTyped;
import 'controls.dart';
import 'window.dart';

/// `SignEditScreen` with an oak sign.
final class HudSign implements HudWindow {
  const HudSign(this.lines);

  static const int count = 4;

  /// [count] of them.
  final List<HudTyped> lines;

  static String line(int index) => 'sign-line-$index';
  static const String done = 'sign-done';

  /// A line takes no letter that makes it wider.
  static const int most = 90;

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => false;

  @override
  void lay(HudSheet sheet) {
    final int middle = sheet.height ~/ 2;
    sheet
      ..fill(0, 0, sheet.width, sheet.height, 0xC0101010, below: 0xD0101010)
      // 24 by 26 pixels, 3.9 times as large.
      ..image(
        'sign/oak',
        sheet.middle - 47,
        middle - 51,
        width: 94,
        height: 102,
      )
      ..centered(
        HudLine.plain(huiText('Edit Sign Message')),
        sheet.middle,
        bandMiddle(0, 33, 9),
      );
    for (final (int index, HudTyped typed) in lines.indexed) {
      final int width = math.max(most, sheet.font.widthOf(typed.text));
      final int x = (sheet.width - width) ~/ 2, y = middle - 46 + index * 10;
      layTyped(
        sheet,
        typed,
        x,
        y,
        width,
        color: 0,
        shadow: false,
        centered: true,
      );
      sheet.spot(line(index), x, y, width, 10, cursor: StageCursor.text);
    }
    layButton(
      sheet,
      HudLine.plain(huiText('Done')),
      sheet.middle - 75,
      bandMiddle(sheet.height - 33, 33, 20),
      150,
      id: done,
    );
  }

  @override
  Iterable<String> get spoken => <String>[
    huiText('Edit Sign Message'),
    for (final HudTyped typed in lines) typed.text,
  ];
}
