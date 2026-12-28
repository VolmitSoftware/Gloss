import 'dart:convert';

import 'json_caret.dart';
import 'json_highlight.dart';

/// What a JSON text may go on with.
enum _Next { value, firstEntry, key, firstKey, colon, more, nothing }

/// The letter at which [source] is no JSON any more, or null when it is JSON.
/// The parser of a browser does not say where.
int? jsonFault(String source) {
  final List<bool> objects = <bool>[];
  _Next next = _Next.value;
  _Next after() => objects.isEmpty ? _Next.nothing : _Next.more;

  for (final JsonSpan span in jsonSpans(source)) {
    final String text = span.token.text;
    if (span.token.kind == JsonTokenKind.plain) {
      final int odd = text.indexOf(_word);
      if (odd >= 0) return span.start + odd;
      continue;
    }
    final bool takesValue = next == _Next.value || next == _Next.firstEntry;
    final bool takesKey = next == _Next.key || next == _Next.firstKey;
    final _Next? then = switch (text) {
      '{' || '[' when takesValue => () {
        objects.add(text == '{');
        return text == '{' ? _Next.firstKey : _Next.firstEntry;
      }(),
      '}' when next == _Next.firstKey || next == _Next.more && objects.last =>
        () {
          objects.removeLast();
          return after();
        }(),
      ']'
          when next == _Next.firstEntry ||
              next == _Next.more && !objects.last =>
        () {
          objects.removeLast();
          return after();
        }(),
      ',' when next == _Next.more => objects.last ? _Next.key : _Next.value,
      ':' when next == _Next.colon => _Next.value,
      _ when span.token.kind == JsonTokenKind.punctuation => null,
      _ when takesKey && text.startsWith('"') && _reads(text) => _Next.colon,
      _ when takesValue && _reads(text) => after(),
      _ => null,
    };
    if (then == null) return span.start;
    next = then;
  }
  return next == _Next.nothing ? null : source.trimRight().length;
}

/// The line of [text], counted from 1, that has the letter [offset].
int lineAt(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length + 1;

/// A letter that is no space between two parts.
final RegExp _word = RegExp(r'[^ \t\r\n]');

bool _reads(String token) {
  try {
    jsonDecode(token);
    return true;
  } on FormatException {
    return false;
  }
}
