import 'dart:math' as math;

import '../../slots.dart' show StageCursor;
import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';
import 'tooltip.dart';

final class HudChatLine {
  const HudChatLine(this.text, {this.age = 0, this.id});

  final HudLine text;

  /// Ticks since it arrived.
  final double age;

  /// What wrote it. Without one a press goes through the line.
  final Object? id;
}

/// What stands in the field of the chat. Places count letters of [text].
final class HudTyped {
  const HudTyped(this.text, {this.caret, this.anchor});

  final String text;

  /// Null while the field does not have the focus.
  final int? caret;

  /// The other end of what is selected, or null.
  final int? anchor;

  @override
  bool operator ==(Object other) =>
      other is HudTyped &&
      other.text == text &&
      other.caret == caret &&
      other.anchor == anchor;

  @override
  int get hashCode => Object.hash(text, caret, anchor);
}

/// The id of a word that the open chat offers over its field.
final class HudSuggestion {
  const HudSuggestion(this.text);

  final String text;

  @override
  bool operator ==(Object other) =>
      other is HudSuggestion && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

/// `ChatComponent`, with the line that is typed while it is open.
final class HudChat implements HudPart {
  const HudChat(
    this.lines, {
    this.typed,
    this.scroll = 0,
    this.tips = const <Object, List<HudLine>>{},
    this.suggestions = const <String>[],
  });

  /// The oldest one first.
  final List<HudChatLine> lines;

  /// The chat is open while it is not null.
  final HudTyped? typed;

  /// How many lines the open chat was scrolled back.
  final int scroll;

  /// What the open chat shows for letters with one of these tags while the
  /// pointer is on them.
  final Map<Object, List<HudLine>> tips;

  /// What can stand in place of the last word of [typed], as for a command.
  final List<String> suggestions;

  static const int width = 320, line = 9, bottom = 40;

  /// How many letters the field takes.
  static const int letters = 256;

  /// The client keeps a line for 200 ticks and lets it fade over the last 20.
  static const int ticks = 200;

  bool get open => typed != null;

  /// The same chat with other [lines].
  HudChat holding(List<HudChatLine> lines) => HudChat(
    lines,
    typed: typed,
    scroll: scroll,
    tips: tips,
    suggestions: suggestions,
  );

  static double alphaFor(double age) {
    final double left = ((1 - age / ticks) * 10).clamp(0, 1);
    return left * left;
  }

  @override
  void lay(HudSheet sheet) {
    final int most = (open ? 180 : 90) ~/ line;
    final int base = sheet.height - bottom;
    int at = 0, passed = 0;
    for (final HudChatLine message in lines.reversed) {
      if (at >= most) break;
      final double alpha = open ? 1 : alphaFor(message.age);
      final bool shows = alpha > 1e-5;
      final int first = at, under = sheet.spots.length;
      for (final HudLine part
          in sheet.font.wrapChat(message.text, width).reversed) {
        if (open && passed++ < scroll) continue;
        if (at >= most) break;
        if (shows) _line(sheet, part, base - (at + 1) * line, alpha);
        at++;
      }
      if (message.id case final Object id when shows && at > first) {
        // Under the links and names of the line.
        sheet.spots.insert(
          under,
          HudSpot(
            id,
            0,
            base - at * line,
            width + 12,
            (at - first) * line,
            label: message.text.plain,
          ),
        );
      }
    }
    if (typed case final HudTyped typed) {
      _field(sheet, typed);
      if (suggestions.isNotEmpty) _suggest(sheet, typed);
      _tip(sheet);
    }
  }

  void _line(HudSheet sheet, HudLine text, int top, double alpha) {
    sheet
      ..fill(0, top, width + 12, line, _faded(0x80000000, alpha))
      // Everything that Gloss sends is a message of the server.
      ..fill(0, top, 2, line, _faded(0xFFD0D0D0, alpha))
      ..words(text, 4, top + 1, alpha: alpha)
      ..tagged(text, 4, top + 1);
  }

  static int _faded(int color, double alpha) =>
      ((color >>> 24) * alpha).round() << 24 | color & 0xFFFFFF;

  void _tip(HudSheet sheet) {
    final ({double x, double y})? at = sheet.pointer;
    if (at == null) return;
    final List<HudLine>? tip = tips[sheet.at(at.x, at.y)?.id];
    if (tip == null) return;
    layTooltip(
      sheet,
      <HudLine>[
        for (final HudLine line in tip)
          ...sheet.font.wrap(line, math.max(sheet.width ~/ 2, 200)),
      ],
      at.x.floor(),
      at.y.floor(),
    );
  }

  void _field(HudSheet sheet, HudTyped typed) {
    final int top = sheet.height - 14;
    sheet
      ..fill(2, top, sheet.width - 4, 12, 0x80000000)
      ..spot(field, 2, top, sheet.width - 4, 12, cursor: StageCursor.text);
    layTyped(sheet, typed, 4, top + 2, sheet.width - 8);
  }

  /// `CommandSuggestions.SuggestionsList`: at most ten, over the word.
  void _suggest(HudSheet sheet, HudTyped typed) {
    const int most = 10, row = 12, plate = 0xD0000000;
    final List<String> shown = suggestions.take(most).toList();
    final int width = suggestions.map(sheet.font.widthOf).reduce(math.max) + 1;
    final String before = typed.text.substring(
      0,
      typed.text.lastIndexOf(' ') + 1,
    );
    final int edge = math.max(0, sheet.width - 4 - width);
    final int x = math.min(4 + sheet.font.widthOf(before), edge) - 1;
    final int bottom = sheet.height - 15, top = bottom - shown.length * row;
    // The client picks the one under the pointer, else the first.
    int picked = 0;
    for (int i = 0; i < shown.length; i++) {
      if (sheet.hovers(x, top + i * row, width, row)) picked = i;
    }
    for (final (int i, String text) in shown.indexed) {
      final int y = top + i * row;
      sheet
        ..fill(x, y, width, row, plate)
        ..words(
          HudLine.plain(text, color: i == picked ? 0xFFFF00 : 0xAAAAAA),
          x + 1,
          y + 2,
        )
        ..spot(HudSuggestion(text), x, y, width, row, label: text);
    }
    if (suggestions.length <= most) return;
    for (final int y in <int>[top - 1, bottom]) {
      sheet.fill(x, y, width, 1, plate);
    }
    for (int i = 0; i < width; i += 2) {
      sheet.fill(x + i, bottom, 1, 1, 0xFFFFFFFF);
    }
  }

  /// Names the field for the pointer.
  static const String field = 'chat-field';

  @override
  Iterable<String> get spoken =>
      spokenLines(<HudLine>[for (final HudChatLine line in lines) line.text]);
}

/// The letters of an `EditBox`, which scrolls to where the caret is.
void layTyped(
  HudSheet sheet,
  HudTyped typed,
  int x,
  int y,
  int width, {
  int color = 0xE0E0E0,
  bool shadow = true,
  bool centered = false,
}) {
  final int caret = typed.caret ?? typed.text.length;
  int wide(int until) => sheet.font.widthOf(typed.text.substring(0, until));
  final int at = wide(caret);
  final int left = centered
      ? x + (width - wide(typed.text.length)) ~/ 2
      : typed.caret == null
      ? x
      : x - math.max(0, at + 8 - width);
  sheet.crop(x - 2, y - 2, width + 4, 12, () {
    final int? anchor = typed.anchor;
    if (anchor != null && anchor != caret) {
      final int other = wide(anchor);
      sheet.fill(
        left + math.min(at, other),
        y - 1,
        (at - other).abs(),
        10,
        0xFF0000FF,
      );
    }
    sheet.words(
      HudLine.plain(typed.text, color: color),
      left,
      y,
      shadow: shadow,
    );
    // It shows for 300 ms and is gone for as long.
    if (typed.caret == null || sheet.tick ~/ 6 % 2 == 1) return;
    if (caret < typed.text.length) {
      sheet.fill(left + at, y - 1, 1, 10, 0xFF000000 | color);
    } else {
      sheet.words(
        HudLine.plain('_', color: color),
        left + at + (at == 0 ? 0 : 1),
        y,
        shadow: shadow,
      );
    }
  });
}
