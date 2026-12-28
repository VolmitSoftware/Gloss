import 'dart:math' as math;

import '../text/font_widths.dart';

/// One plate of the box, in text pixels from the middle of the text.
typedef HologramBoxPart = ({double x, double y, int width, int height});

/// How large the box around a display is, in text pixels:
/// `HologramBoxLayout.java`.
final class HologramBoxLayout {
  const HologramBoxLayout._({
    required this.textWidth,
    required this.textHeight,
    required this.padding,
    required this.border,
  });

  /// [text] is what the client gets, with `§` codes.
  factory HologramBoxLayout.of(
    String text, {
    int lineWidth = 16384,
    required int padding,
    required int border,
  }) {
    int most = 0, width = 0, lines = 1, atSpace = -1, afterSpace = 0;
    bool bold = false;
    void end(int ink) {
      most = math.max(most, ink);
      atSpace = -1;
      lines++;
    }

    int index = 0;
    while (index < text.length) {
      final String letter = text[index];
      if (letter == '§' && index + 1 < text.length) {
        final String code = text[index + 1].toLowerCase();
        if (code == 'l') bold = true;
        if ('0123456789abcdefrx'.contains(code)) bold = false;
        index += code == 'x' && index + 13 < text.length ? 14 : 2;
        continue;
      }
      if ('\n\r\u2028\u2029'.contains(letter)) {
        end(width);
        width = 0;
        index += text.startsWith('\r\n', index) ? 2 : 1;
        continue;
      }
      final int first = text.codeUnitAt(index);
      final bool pair = first & 0xFC00 == 0xD800 && index + 1 < text.length;
      index += pair ? 2 : 1;
      if (first < 0x20 || first >= 0x7F && first < 0xA0) continue;
      final int advance = pair
          ? 6 + (bold ? 1 : 0)
          : mapLetterAdvance(first, bold: bold);
      if (width > 0 && width + advance > lineWidth) {
        final bool spaced = atSpace >= 0;
        final int rest = spaced ? width - afterSpace : 0;
        end(spaced ? atSpace : width);
        width = rest;
        if (letter == ' ') continue;
      }
      if (letter == ' ') {
        atSpace = width;
        afterSpace = width + advance;
      }
      width += advance;
    }
    return HologramBoxLayout._(
      textWidth: math.max(most, width) + 1,
      textHeight: lines * 10,
      padding: padding,
      border: border,
    );
  }

  final int textWidth, textHeight, padding, border;

  int get panelWidth => textWidth + padding * 2;
  int get panelHeight => textHeight + padding * 2;
  int get frameWidth => panelWidth + border * 2;
  int get frameHeight => panelHeight + border * 2;

  HologramBoxPart get panel =>
      (x: 0, y: 0, width: panelWidth, height: panelHeight);

  /// Top, bottom, left and right.
  List<HologramBoxPart> get edges {
    if (border == 0) return const <HologramBoxPart>[];
    final double up = (panelHeight + border) / 2;
    final double side = (panelWidth + border) / 2;
    return <HologramBoxPart>[
      (x: 0, y: up, width: frameWidth, height: border),
      (x: 0, y: -up, width: frameWidth, height: border),
      (x: -side, y: 0, width: border, height: panelHeight),
      (x: side, y: 0, width: border, height: panelHeight),
    ];
  }
}
