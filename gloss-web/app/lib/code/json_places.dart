import '../property/json_path.dart';
import 'json_caret.dart';
import 'json_highlight.dart';

/// Where a setting stands in a text: its key with its value, or an entry of a
/// list.
typedef JsonPlace = ({JsonPath path, int start, int valueStart, int end});

extension JsonPlaceText on JsonPlace {
  String textIn(String source) => source.substring(start, end);
}

/// Finds settings in a JSON text and says which one is at a letter. A text that
/// is half typed is read as far as it makes sense.
final class JsonPlaces {
  factory JsonPlaces(String source) {
    final List<JsonPlace> places = <JsonPlace>[];
    final List<_Open> open = <_Open>[];
    void end(int at) {
      if (open.isEmpty) return;
      final _Open value = open.removeLast();
      places.add((
        path: value.path,
        start: value.start,
        valueStart: value.valueStart,
        end: at,
      ));
    }

    for (final JsonSpan span in jsonSpans(source)) {
      final String text = span.token.text;
      if (span.token.kind == JsonTokenKind.plain) continue;
      final _Open? within = open.lastOrNull;
      switch (text) {
        case '}' || ']':
          end(span.end);
        case ',':
          within?.next();
        case ':':
          within?.hasColon = true;
        case _ when within != null && within.isObject && !within.hasColon:
          within
            ..key = jsonUnquote(text)
            ..keyStart = span.start;
        case _:
          final int start = within?.keyStart ?? span.start;
          final JsonPath path = within?.entry ?? JsonPath.document;
          if (text == '{' || text == '[') {
            open.add(_Open(path, start, span.start, isObject: text == '{'));
          } else {
            places.add((
              path: path,
              start: start,
              valueStart: span.start,
              end: span.end,
            ));
          }
      }
    }
    while (open.isNotEmpty) {
      end(source.length);
    }
    return JsonPlaces._(<String, JsonPlace>{
      for (final JsonPlace place in places) place.path.text: place,
    });
  }

  JsonPlaces._(this._byPath);

  final Map<String, JsonPlace> _byPath;

  JsonPlace? of(JsonPath path) => _byPath[path.text];

  /// The place of [path], or of what is around it when the text leaves it out.
  JsonPlace? near(JsonPath path) {
    JsonPath? at = path;
    while (at != null) {
      if (_byPath[at.text] case final JsonPlace place) return place;
      at = at.parent;
    }
    return null;
  }

  /// The key that a caret at [offset] of [source] belongs to: the one of its
  /// value, or of what is around it. Outside of every key it is the one
  /// before, or the first.
  int? keyFor(int offset, String source) {
    final int start = source.substring(0, offset).lastIndexOf('\n') + 1;
    final int next = source.indexOf('\n', offset);
    final String line = source.substring(start, next < 0 ? null : next);
    final int first = start + line.length - line.trimLeft().length;
    final int last = start + line.replaceFirst(_rest, '').length;
    JsonPlace? place = at(offset.clamp(first, last < first ? first : last));
    while (place != null && place.start == place.valueStart) {
      final JsonPath? above = place.path.parent;
      place = above == null ? null : of(above);
    }
    if (place != null) return place.start;
    final Iterable<int> keys = <int>[
      for (final JsonPlace place in _byPath.values)
        if (place.start < place.valueStart) place.start,
    ]..sort();
    return keys.where((int start) => start < offset).lastOrNull ??
        keys.firstOrNull;
  }

  static final RegExp _rest = RegExp(r'[\s,]*$');

  /// The innermost setting with the letter at [offset].
  JsonPlace? at(int offset) {
    JsonPlace? found;
    for (final JsonPlace place in _byPath.values) {
      if (offset < place.start || offset > place.end) continue;
      if (found == null || place.end - place.start < found.end - found.start) {
        found = place;
      }
    }
    return found;
  }
}

/// An object or a list whose end has not come yet.
final class _Open {
  _Open(this.path, this.start, this.valueStart, {required this.isObject});

  final JsonPath path;
  final int start, valueStart;
  final bool isObject;

  String? key;
  int? keyStart;
  bool hasColon = false;
  int index = 0;

  JsonPath get entry => isObject ? path.key(key ?? '') : path.at(index);

  void next() {
    key = keyStart = null;
    hasColon = false;
    index++;
  }
}

/// Where the setting at [caret] of the text [before] stands in [after]. A
/// caret in a value keeps its place there.
int caretIn(String before, int caret, String after) {
  final JsonPlace? was = JsonPlaces(before).at(caret);
  if (was == null) return caret.clamp(0, after.length);
  final JsonPlaces places = JsonPlaces(after);
  final JsonPlace? now = places.of(was.path);
  if (now == null) return (places.near(was.path)?.start ?? 0);
  return caret < was.valueStart
      ? (now.start + caret - was.start).clamp(now.start, now.valueStart)
      : (now.valueStart + caret - was.valueStart).clamp(
          now.valueStart,
          now.end,
        );
}
