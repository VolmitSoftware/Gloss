import 'dart:math' as math;

import '../../slots.dart' show StageCursor;
import '../hud_font.dart';
import '../hud_mark.dart';
import '../hud_text.dart';
import 'chat.dart' show HudTyped, layTyped;
import 'controls.dart';
import 'tooltip.dart';
import 'window.dart';

/// Something in the column of a dialog. What has an id answers a press.
sealed class HudControl {
  const HudControl();

  ({int width, int height}) sizeOn(HudFont font);
  void lay(HudSheet sheet, int x, int y);
  Iterable<HudLine> get said;
}

/// `FocusableTextWidget` with a padding of 4.
final class HudMessage extends HudControl {
  const HudMessage(this.text, {required this.width});

  final HudLine text;
  final int width;

  @override
  ({int width, int height}) sizeOn(HudFont font) =>
      (width: width, height: font.wrap(text, width).length * 9 + 8);

  @override
  void lay(HudSheet sheet, int x, int y) {
    final int inner = math.max(1, width - 8);
    for (final (int i, HudLine line) in sheet.font.wrap(text, inner).indexed) {
      sheet.words(
        line,
        x + 4 + inner ~/ 2 - sheet.font.width(line) ~/ 2,
        y + 4 + i * 9,
      );
    }
  }

  @override
  Iterable<HudLine> get said => text.split;
}

/// `Checkbox`.
final class HudCheck extends HudControl {
  const HudCheck(this.id, this.label, {required this.on});

  final Object id;
  final HudLine label;
  final bool on;

  @override
  ({int width, int height}) sizeOn(HudFont font) => (
    width: 21 + font.width(label),
    height: math.max(17, label.split.length * 9),
  );

  @override
  void lay(HudSheet sheet, int x, int y) {
    final (:int width, :int height) = sizeOn(sheet.font);
    final bool hovered = sheet.hovers(x, y, width, height);
    sheet.image(
      'widget/checkbox${on ? '_selected' : ''}${hovered ? '_highlighted' : ''}',
      x,
      y,
      width: 17,
      height: 17,
    );
    final List<HudLine> lines = label.split;
    for (final (int i, HudLine line) in lines.indexed) {
      sheet.words(line, x + 21, y + 8 - lines.length * 9 ~/ 2 + i * 9);
    }
    sheet.spot(id, x, y, width, height, label: label.plain, pressed: on);
  }

  @override
  Iterable<HudLine> get said => <HudLine>[label];
}

/// `Button`, also the one that goes through the options of an input.
final class HudButton extends HudControl {
  const HudButton(
    this.label, {
    required this.width,
    this.id,
    this.tooltip,
    this.on = true,
  });

  final Object? id;
  final HudLine label;
  final int width;
  final HudLine? tooltip;
  final bool on;

  @override
  ({int width, int height}) sizeOn(HudFont font) => (width: width, height: 20);

  @override
  void lay(HudSheet sheet, int x, int y) =>
      layButton(sheet, label, x, y, width, id: id, enabled: on);

  @override
  Iterable<HudLine> get said => <HudLine>[label];
}

/// `AbstractSliderButton`. [share] is where the handle stands, 0 to 1.
final class HudSlider extends HudControl {
  const HudSlider(
    this.id,
    this.label, {
    required this.width,
    required this.share,
  });

  final Object id;
  final HudLine label;
  final int width;
  final double share;

  /// Where a press at [x] of the screen puts the handle of a slider that
  /// starts at [left].
  static double shareAt(double x, int left, int width) =>
      width <= 8 ? 0 : ((x - (left + 4)) / (width - 8)).clamp(0, 1);

  @override
  ({int width, int height}) sizeOn(HudFont font) => (width: width, height: 20);

  @override
  void lay(HudSheet sheet, int x, int y) {
    sheet
      ..image('widget/slider', x, y, width: width, height: 20)
      ..image(
        sheet.hovers(x, y, width, 20)
            ? 'widget/slider_handle_highlighted'
            : 'widget/slider_handle',
        x + (share * (width - 8)).toInt(),
        y,
        width: 8,
        height: 20,
      );
    layLabel(sheet, label, x + 2, y, width - 4, 20);
    sheet.spot(id, x, y, width, 20, label: label.plain);
  }

  @override
  Iterable<HudLine> get said => <HudLine>[label];
}

/// `EditBox`, or `MultiLineEditBox` with a [height], under its label.
final class HudField extends HudControl {
  const HudField(
    this.id,
    this.typed, {
    required this.width,
    this.label,
    this.height,
  });

  final Object id;
  final HudTyped typed;
  final int width;
  final HudLine? label;
  final int? height;

  int get _box => height ?? 20;

  @override
  ({int width, int height}) sizeOn(HudFont font) => (
    width: math.max(width, label == null ? 0 : font.width(label!)),
    height: _box + (label == null ? 0 : 13),
  );

  @override
  void lay(HudSheet sheet, int x, int y) {
    if (label case final HudLine label) {
      sheet.words(label, x, y);
      y += 13;
    }
    sheet
      ..image(
        typed.caret == null
            ? 'widget/text_field'
            : 'widget/text_field_highlighted',
        x,
        y,
        width: width,
        height: _box,
      )
      ..spot(id, x, y, width, _box, cursor: StageCursor.text);
    if (height == null) {
      layTyped(sheet, typed, x + 4, y + 6, width - 8);
      return;
    }
    _lines(sheet, x + 4, y + 4, _box - 8);
  }

  /// `MultiLineEditBox.extractContents`, scrolled to where the caret is.
  void _lines(HudSheet sheet, int x, int y, int height) {
    final String text = typed.text;
    final HudFont font = sheet.font;
    final List<HudLine> lines = font.wrap(
      HudLine.plain(text, color: 0xE0E0E0),
      width - 8,
    );
    // A space or a break where the text goes on in the next line is in none.
    final List<int> starts = <int>[];
    int next = 0;
    for (final HudLine line in lines) {
      starts.add(next);
      next += line.plain.length;
      if (next < text.length && ' \n'.contains(text[next])) next++;
    }
    int lineOf(int place) =>
        math.max(0, starts.lastIndexWhere((int start) => start <= place));
    int wide(int line, int until) {
      final String words = lines[line].plain;
      return font.widthOf(
        words.substring(0, (until - starts[line]).clamp(0, words.length)),
      );
    }

    final int caret = typed.caret ?? text.length;
    final int row = lineOf(caret);
    final int first = math.max(0, row + 1 - math.max(1, height ~/ 9));
    int top(int line) => y + (line - first) * 9;
    sheet.crop(x - 3, y - 3, width - 2, height + 6, () {
      final int from = math.min(caret, typed.anchor ?? caret);
      final int to = math.max(caret, typed.anchor ?? caret);
      for (int i = first; i < lines.length; i++) {
        if (from < to && i >= lineOf(from) && i <= lineOf(to)) {
          final int left = wide(i, from);
          sheet.fill(x + left, top(i), wide(i, to) - left, 9, 0xFF0000FF);
        }
        sheet.words(lines[i], x, top(i));
      }
      if (typed.caret == null || sheet.tick ~/ 6 % 2 == 1) return;
      final int left = x + wide(row, caret);
      if (caret < text.length) {
        sheet.fill(left, top(row) - 1, 1, 10, 0xFFD0D0D0);
      } else {
        sheet.words(HudLine.plain('_', color: 0xD0D0D0), left, top(row));
      }
    });
  }

  @override
  Iterable<HudLine> get said => <HudLine>[?label, HudLine.plain(typed.text)];
}

/// `DialogScreen.packControlsIntoColumns`: rows with 2 between them, and what
/// is left over in the middle of the last one.
final class HudGrid extends HudControl {
  const HudGrid(this.buttons, {required this.columns});

  final List<HudButton> buttons;
  final int columns;

  List<int> get _widths {
    final int full = buttons.length ~/ columns * columns;
    final List<int> widths = List<int>.filled(math.min(columns, full), 0);
    for (int i = 0; i < full; i++) {
      widths[i % columns] = math.max(widths[i % columns], buttons[i].width);
    }
    return widths;
  }

  static int _wide(Iterable<int> widths) => widths.isEmpty
      ? 0
      : widths.reduce((int a, int b) => a + b) + (widths.length - 1) * 2;

  Iterable<int> get _last => <int>[
    for (final HudButton button in buttons.skip(
      buttons.length ~/ columns * columns,
    ))
      button.width,
  ];

  @override
  ({int width, int height}) sizeOn(HudFont font) => (
    width: math.max(_wide(_widths), _wide(_last)),
    height: math.max(0, (buttons.length + columns - 1) ~/ columns * 22 - 2),
  );

  @override
  void lay(HudSheet sheet, int x, int y) {
    final int width = sizeOn(sheet.font).width;
    final List<int> widths = _widths;
    final int full = buttons.length ~/ columns * columns;
    int left = x;
    for (int i = 0; i < full; i++) {
      final int column = i % columns;
      if (column == 0) left = x + (width - _wide(widths)) ~/ 2;
      final HudButton button = buttons[i];
      button.lay(
        sheet,
        left + (widths[column] - button.width) ~/ 2,
        y + i ~/ columns * 22,
      );
      left += widths[column] + 2;
    }
    left = x + (width - _wide(_last)) ~/ 2;
    for (final HudButton button in buttons.skip(full)) {
      button.lay(sheet, left, y + full ~/ columns * 22);
      left += button.width + 2;
    }
  }

  @override
  Iterable<HudLine> get said =>
      buttons.expand((HudButton button) => button.said);
}

/// `DialogScreen`: a title, a column that scrolls, and buttons at the bottom.
final class HudDialog implements HudWindow {
  const HudDialog(
    this.title, {
    this.body = const <HudControl>[],
    this.buttons = const <HudButton>[],
    this.scroll = 0,
  });

  final HudLine title;
  final List<HudControl> body;

  /// Below everything, 8 apart. Without one the column has the room.
  final List<HudButton> buttons;
  final int scroll;

  static const int _header = 33, _gap = 10;

  int get _footer => buttons.isEmpty ? 5 : 33;

  @override
  bool get fillsScreen => false;
  @override
  bool get blurs => true;

  int _heightOn(HudFont font) => body.isEmpty
      ? 0
      : body
                .map((HudControl each) => each.sizeOn(font).height)
                .reduce((int a, int b) => a + b) +
            (body.length - 1) * _gap;

  /// How far the column can be scrolled on [sheet].
  int scrollsOn(HudSheet sheet) =>
      math.max(0, _heightOn(sheet.font) - (sheet.height - _header - _footer));

  @override
  void lay(HudSheet sheet) {
    sheet.fill(0, 0, sheet.width, sheet.height, 0x40000000);
    _head(sheet);
    final int all = _heightOn(sheet.font);
    final int room = sheet.height - _header - _footer;
    final int shown = math.min(all, room);
    final int top = math.min(_header + 30, sheet.height - _footer - shown);
    final int most = scrollsOn(sheet);
    final int from = scroll.clamp(0, most);
    sheet.crop(0, top, sheet.width, shown, () {
      final int first = sheet.spots.length;
      int y = top - from;
      for (final HudControl each in body) {
        final (:int width, :int height) = each.sizeOn(sheet.font);
        if (y + height > top && y < top + shown) {
          each.lay(sheet, sheet.middle - width ~/ 2, y);
        }
        y += height + _gap;
      }
      _cutSpots(sheet, first, top, top + shown);
    });
    if (most > 0) _bar(sheet, top, shown, all, from / most);
    _foot(sheet);
    _tips(sheet);
  }

  void _head(HudSheet sheet) {
    final int width = sheet.font.width(title);
    int x = (sheet.width - width - 30) ~/ 2;
    int y = bandMiddle(0, _header, 20);
    sheet.words(title, x, bandMiddle(0, _header, 9));
    x += width + 10;
    if (x < 0 || x > sheet.width - 20) {
      x = math.max(0, sheet.width - 40);
      y = 5;
    }
    sheet.image(
      sheet.hovers(x, y, 20, 20)
          ? 'dialog/warning_button_highlighted'
          : 'dialog/warning_button',
      x,
      y,
    );
  }

  void _foot(HudSheet sheet) {
    if (buttons.isEmpty) return;
    final int wide = HudGrid._wide(<int>[
      for (final HudButton button in buttons) button.width + 6,
    ]);
    int x = (sheet.width - wide + 6) ~/ 2;
    final int y = bandMiddle(sheet.height - _footer, _footer, 20);
    for (final HudButton button in buttons) {
      button.lay(sheet, x, y);
      x += button.width + 8;
    }
  }

  void _bar(HudSheet sheet, int top, int shown, int all, double share) {
    int widest = 0;
    for (final HudControl each in body) {
      widest = math.max(widest, each.sizeOn(sheet.font).width);
    }
    final int x = math.min(sheet.middle + widest ~/ 2 + 4, sheet.width - 6);
    final int height = (shown * shown ~/ all).clamp(
      32,
      math.max(32, shown - 8),
    );
    sheet
      ..image('widget/scroller_background', x, top, width: 6, height: shown)
      ..image(
        'widget/scroller',
        x,
        top + (share * (shown - height)).toInt(),
        width: 6,
        height: height,
      );
  }

  /// What was scrolled away does not take the pointer.
  static void _cutSpots(HudSheet sheet, int first, int top, int bottom) {
    final List<HudSpot> cut = <HudSpot>[
      for (final HudSpot spot in sheet.spots.skip(first))
        if (spot.y >= top && spot.y + spot.height <= bottom) spot,
    ];
    sheet.spots
      ..length = first
      ..addAll(cut);
  }

  void _tips(HudSheet sheet) {
    final ({double x, double y})? at = sheet.pointer;
    if (at == null) return;
    final Object? under = sheet.at(at.x, at.y)?.id;
    if (under == null) return;
    for (final HudButton button in <HudButton>[
      ...buttons,
      for (final HudControl each in body)
        if (each is HudButton) each else if (each is HudGrid) ...each.buttons,
    ]) {
      if (button.id == under && button.tooltip != null) {
        // `Tooltip.splitTooltip` breaks at 170.
        layTooltip(
          sheet,
          sheet.font.wrap(button.tooltip!, 170),
          at.x.floor(),
          at.y.floor(),
        );
      }
    }
  }

  @override
  Iterable<String> get spoken => <String>[
    title.plain,
    for (final HudControl each in body)
      for (final HudLine line in each.said) line.plain,
    for (final HudButton button in buttons) button.label.plain,
  ];
}
