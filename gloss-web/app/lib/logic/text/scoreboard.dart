part of '../gloss_text.dart';

String _scoreboardText(String value) =>
    _normalizeScoreboardCharacters(glossTranslateColors(value));

String _normalizeScoreboardCharacters(String input) {
  final StringBuffer out = StringBuffer();
  int index = 0;
  while (index < input.length) {
    final int codeUnit = input.codeUnitAt(index);
    if (_isHighSurrogate(codeUnit)) {
      if (index + 1 < input.length &&
          _isLowSurrogate(input.codeUnitAt(index + 1))) {
        out.write(input.substring(index, index + 2));
        index += 2;
        continue;
      }
      index++;
      continue;
    }
    if (_isLowSurrogate(codeUnit)) {
      index++;
      continue;
    }
    if (codeUnit == 0x0D ||
        codeUnit == 0x0A ||
        codeUnit == 0x2028 ||
        codeUnit == 0x2029) {
      out.write(' ');
      if (codeUnit == 0x0D &&
          index + 1 < input.length &&
          input.codeUnitAt(index + 1) == 0x0A) {
        index++;
      }
      index++;
      continue;
    }
    out.writeCharCode(codeUnit);
    index++;
  }
  return out.toString();
}

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;

bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;
