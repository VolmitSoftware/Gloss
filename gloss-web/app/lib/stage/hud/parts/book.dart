import 'dart:math' as math;

import '../../../l10n/hui_localizations.dart';
import '../hud_mark.dart';
import '../hud_text.dart';
import 'controls.dart';
import 'window.dart';

/// `BookViewScreen`: a written book at one of its pages.
final class HudBook implements HudWindow {
  const HudBook(this.text, {this.page = 0, this.pages = 1});

  final HudLine text;
  final int page, pages;

  static const String done = 'book-done',
      next = 'book-next',
      back = 'book-back';

  /// The colour of letters that have none of their own.
  static const int ink = 0;
  static const int _side = 192, _top = 2, _rows = 14;

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => false;

  @override
  void lay(HudSheet sheet) {
    final int left = (sheet.width - _side) ~/ 2;
    final HudLine number = HudLine.plain(_number, color: ink);
    sheet
      ..fill(0, 0, sheet.width, sheet.height, 0xC0101010, below: 0xD0101010)
      ..image('book', left, _top)
      ..words(
        number,
        left + 148 - sheet.font.width(number),
        _top + 16,
        shadow: false,
      );
    final List<HudLine> lines = sheet.font.wrap(text, 114);
    for (int i = 0; i < math.min(_rows, lines.length); i++) {
      sheet.words(lines[i], left + 36, _top + 30 + i * 9, shadow: false);
    }
    if (page < pages - 1) {
      _turn(
        sheet,
        next,
        'widget/page_forward',
        huiText('Next page'),
        left + 116,
      );
    }
    if (page > 0) {
      _turn(
        sheet,
        back,
        'widget/page_backward',
        huiText('Previous page'),
        left + 43,
      );
    }
    layButton(
      sheet,
      HudLine.plain(huiText('Done')),
      (sheet.width - 200) ~/ 2,
      _top + _side + 2,
      200,
      id: done,
    );
  }

  static void _turn(
    HudSheet sheet,
    String id,
    String sprite,
    String label,
    int x,
  ) => sheet
    ..image(sprite, x, _top + 157)
    ..spot(id, x, _top + 157, 23, 13, label: label);

  String get _number => huiText('Page {page} of {pages}', <String, Object?>{
    'page': page + 1,
    'pages': math.max(1, pages),
  });

  @override
  Iterable<String> get spoken => <String>[_number, text.plain];
}
