/// Reads calls and strings out of Dart sources without a parser.
part of '../localization_catalog.dart';

int _firstArgumentEnd(String source, int start, int callClose) {
  int parenthesisDepth = 0;
  int bracketDepth = 0;
  int braceDepth = 0;
  int cursor = start;
  while (cursor < callClose) {
    final _DartString? literal = _readString(source, cursor);
    if (literal != null) {
      cursor = literal.end;
      continue;
    }
    final String character = source[cursor];
    if (character == '(') parenthesisDepth++;
    if (character == ')') parenthesisDepth--;
    if (character == '[') bracketDepth++;
    if (character == ']') bracketDepth--;
    if (character == '{') braceDepth++;
    if (character == '}') braceDepth--;
    if (character == ',' &&
        parenthesisDepth == 0 &&
        bracketDepth == 0 &&
        braceDepth == 0) {
      return cursor;
    }
    cursor++;
  }
  return callClose;
}

int _statementEnd(String source, int start) {
  int parenthesisDepth = 0;
  int bracketDepth = 0;
  int braceDepth = 0;
  int cursor = start;
  while (cursor < source.length) {
    final _DartString? literal = _readString(source, cursor);
    if (literal != null) {
      cursor = literal.end;
      continue;
    }
    if (source.startsWith('//', cursor)) {
      final int newline = source.indexOf('\n', cursor + 2);
      cursor = newline < 0 ? source.length : newline + 1;
      continue;
    }
    if (source.startsWith('/*', cursor)) {
      final int close = source.indexOf('*/', cursor + 2);
      cursor = close < 0 ? source.length : close + 2;
      continue;
    }
    final String character = source[cursor];
    if (character == '(') parenthesisDepth++;
    if (character == ')') parenthesisDepth--;
    if (character == '[') bracketDepth++;
    if (character == ']') bracketDepth--;
    if (character == '{') braceDepth++;
    if (character == '}') braceDepth--;
    if (character == ';' &&
        parenthesisDepth == 0 &&
        bracketDepth == 0 &&
        braceDepth == 0) {
      return cursor;
    }
    cursor++;
  }
  return -1;
}

Iterable<_Call> _callsNamed(String source, String name) sync* {
  final RegExp pattern = RegExp('\\b${RegExp.escape(name)}\\s*\\(');
  for (final RegExpMatch match in pattern.allMatches(source)) {
    final int open = source.indexOf('(', match.start);
    final int close = _matchingDelimiter(source, open, '(', ')');
    if (close >= 0) yield _Call(open, close);
  }
}

Iterable<_Call> _thrownCallsNamed(String source, String name) sync* {
  final RegExp pattern = RegExp('\\bthrow\\s+(?:const\\s+)?$name\\s*\\(');
  for (final RegExpMatch match in pattern.allMatches(source)) {
    final int open = source.indexOf('(', match.start);
    final int close = _matchingDelimiter(source, open, '(', ')');
    if (close >= 0) yield _Call(open, close);
  }
}

int _matchingDelimiter(
  String source,
  int open,
  String openCharacter,
  String closeCharacter,
) {
  int depth = 0;
  int cursor = open;
  while (cursor < source.length) {
    final _DartString? literal = _readString(source, cursor);
    if (literal != null) {
      cursor = literal.end;
      continue;
    }
    if (source.startsWith('//', cursor)) {
      final int newline = source.indexOf('\n', cursor + 2);
      cursor = newline < 0 ? source.length : newline + 1;
      continue;
    }
    if (source.startsWith('/*', cursor)) {
      final int end = source.indexOf('*/', cursor + 2);
      cursor = end < 0 ? source.length : end + 2;
      continue;
    }
    final String character = source[cursor];
    if (character == openCharacter) depth++;
    if (character == closeCharacter) {
      depth--;
      if (depth == 0) return cursor;
    }
    cursor++;
  }
  return -1;
}

_DartString? _readAdjacentStrings(String source, int offset) {
  _DartString? first = _readString(source, offset);
  if (first == null) return null;
  final StringBuffer value = StringBuffer(first.value);
  bool interpolated = first.interpolated;
  int end = first.end;
  while (true) {
    final int nextOffset = _skipTrivia(source, end);
    final _DartString? next = _readString(source, nextOffset);
    if (next == null) break;
    value.write(next.value);
    interpolated = interpolated || next.interpolated;
    end = next.end;
  }
  return _DartString(value.toString(), end, interpolated);
}

_DartString? _readString(String source, int offset) {
  if (offset >= source.length) return null;
  int cursor = offset;
  bool raw = false;
  if ((source[cursor] == 'r' || source[cursor] == 'R') &&
      cursor + 1 < source.length &&
      (source[cursor + 1] == "'" || source[cursor + 1] == '"')) {
    raw = true;
    cursor++;
  }
  if (source[cursor] != "'" && source[cursor] != '"') return null;
  final String quote = source[cursor];
  final bool triple = source.startsWith(quote * 3, cursor);
  final int delimiterLength = triple ? 3 : 1;
  cursor += delimiterLength;
  final StringBuffer value = StringBuffer();
  bool interpolated = false;
  while (cursor < source.length) {
    if (source.startsWith(quote * delimiterLength, cursor)) {
      return _DartString(
        value.toString(),
        cursor + delimiterLength,
        interpolated,
      );
    }
    final String character = source[cursor];
    if (!raw && character == r'\') {
      if (cursor + 1 >= source.length) break;
      final String escaped = source[cursor + 1];
      final Map<String, String> simple = <String, String>{
        'n': '\n',
        'r': '\r',
        't': '\t',
        'b': '\b',
        'f': '\f',
        'v': '\u000b',
        r'\': r'\',
        "'": "'",
        '"': '"',
        r'$': r'$',
      };
      if (simple.containsKey(escaped)) {
        value.write(simple[escaped]);
        cursor += 2;
        continue;
      }
      if (escaped == 'u' || escaped == 'x') {
        final _Escape? codePoint = _readCodePointEscape(source, cursor);
        if (codePoint != null) {
          value.write(String.fromCharCode(codePoint.codePoint));
          cursor = codePoint.end;
          continue;
        }
      }
      value.write(escaped);
      cursor += 2;
      continue;
    }
    if (!raw && character == r'$') interpolated = true;
    value.write(character);
    cursor++;
  }
  return null;
}

_Escape? _readCodePointEscape(String source, int slash) {
  final String kind = source[slash + 1];
  if (kind == 'x' && slash + 4 <= source.length) {
    final String digits = source.substring(slash + 2, slash + 4);
    final int? value = int.tryParse(digits, radix: 16);
    return value == null ? null : _Escape(value, slash + 4);
  }
  if (kind != 'u') return null;
  if (slash + 3 < source.length && source[slash + 2] == '{') {
    final int close = source.indexOf('}', slash + 3);
    if (close < 0) return null;
    final int? value = int.tryParse(
      source.substring(slash + 3, close),
      radix: 16,
    );
    return value == null ? null : _Escape(value, close + 1);
  }
  if (slash + 6 > source.length) return null;
  final int? value = int.tryParse(
    source.substring(slash + 2, slash + 6),
    radix: 16,
  );
  return value == null ? null : _Escape(value, slash + 6);
}

int _skipTrivia(String source, int offset) {
  int cursor = offset;
  while (cursor < source.length) {
    if (_whitespacePattern.hasMatch(source[cursor])) {
      cursor++;
      continue;
    }
    if (source.startsWith('//', cursor)) {
      final int newline = source.indexOf('\n', cursor + 2);
      cursor = newline < 0 ? source.length : newline + 1;
      continue;
    }
    if (source.startsWith('/*', cursor)) {
      final int end = source.indexOf('*/', cursor + 2);
      cursor = end < 0 ? source.length : end + 2;
      continue;
    }
    break;
  }
  return cursor;
}

final class _Call {
  const _Call(this.openParenthesis, this.closeParenthesis);

  final int openParenthesis;
  final int closeParenthesis;
}

final class _DartString {
  const _DartString(this.value, this.end, this.interpolated);

  final String value;
  final int end;
  final bool interpolated;
}

final class _Escape {
  const _Escape(this.codePoint, this.end);

  final int codePoint;
  final int end;
}
