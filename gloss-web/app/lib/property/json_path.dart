/// Where a value stands in a document: `components[2].data.icon.text`,
/// written as the checks write it. A name with a dot, a bracket or a quote
/// stands in quotes: `names["minecraft:a.b"]`.
///
/// ```dart
/// const JsonPath offset = JsonPath('components[2].offset');
/// offset.at(1).read(document);
/// ```
library;

import '../logic/json_schema.dart';

extension type const JsonPath(String text) {
  /// The document itself.
  static const JsonPath document = JsonPath('');

  /// Names are strings and places in a list are ints.
  factory JsonPath.of(Iterable<Object> steps) {
    JsonPath path = document;
    for (final Object step in steps) {
      path = step is int ? path.at(step) : path.key('$step');
    }
    return path;
  }

  /// The path of a problem, which the checks write in two ways: with a
  /// leading `$.` and without. Names with dots are not quoted there, so they
  /// are looked up in [json].
  factory JsonPath.ofIssue(String issue, Object? json) {
    String rest = issue.startsWith(r'$') ? issue.substring(1) : issue;
    final List<Object> steps = <Object>[];
    Object? node = json;
    while (rest.isNotEmpty) {
      if (rest.startsWith('.')) {
        rest = rest.substring(1);
        continue;
      }
      final (Object, int)? bracket = _bracketAt(rest, 0);
      final Object step;
      final int length;
      if (bracket != null) {
        (step, length) = bracket;
      } else {
        final String name = _longestName(rest, node) ?? _plainName(rest);
        step = name;
        length = name.isEmpty ? 1 : name.length;
      }
      rest = rest.substring(length);
      if (step == '') continue;
      steps.add(step);
      node = _child(node, step);
    }
    return JsonPath.of(steps);
  }

  bool get isDocument => text.isEmpty;

  JsonPath key(String name) {
    if (name.isEmpty || _odd.hasMatch(name)) {
      final String quoted = name.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
      return JsonPath('$text["$quoted"]');
    }
    return JsonPath(text.isEmpty ? name : '$text.$name');
  }

  JsonPath at(int index) => JsonPath('$text[$index]');

  /// [below], read from here.
  JsonPath join(JsonPath below) {
    if (text.isEmpty) return below;
    if (below.text.isEmpty) return this;
    return JsonPath(
      below.text.startsWith('[') ? '$text${below.text}' : '$text.${below.text}',
    );
  }

  /// Names as [String] and places in lists as [int], from the document down.
  List<Object> get steps => _stepsOf(text);

  /// A name, a place in a list, or null for the document.
  Object? get last => text.isEmpty ? null : steps.last;

  JsonPath? get parent {
    if (text.isEmpty) return null;
    final List<Object> all = steps;
    return JsonPath.of(all.take(all.length - 1));
  }

  /// Whether [other] is this place or one inside it.
  bool contains(JsonPath other) {
    if (text.isEmpty || text == other.text) return true;
    if (!other.text.startsWith(text)) return false;
    final int next = other.text.codeUnitAt(text.length);
    return next == _dot || next == _open;
  }

  /// This path as seen from [root], or null when it is not inside it.
  JsonPath? from(JsonPath root) {
    if (!root.contains(this)) return null;
    if (root.text.isEmpty) return this;
    final String rest = text.substring(root.text.length);
    return JsonPath(rest.startsWith('.') ? rest.substring(1) : rest);
  }

  Object? read(Object? json) {
    Object? node = json;
    for (final Object step in steps) {
      node = _child(node, step);
      if (node == null) return null;
    }
    return node;
  }

  /// Whether something is written here, a null included.
  bool exists(Object? json) {
    final JsonPath? above = parent;
    if (above == null) return json != null;
    final Object? holder = above.read(json);
    return switch ((holder, last)) {
      (final Map<String, Object?> map, final String name) => map.containsKey(
        name,
      ),
      (final List<Object?> list, final int index) =>
        index >= 0 && index < list.length,
      _ => false,
    };
  }

  /// What the JSON model says about this place. [json] is the value at
  /// [root]; it tells which shape a value with a type has.
  GlossJsonField? field(GlossJsonNode root, Object? json) =>
      _described(root, json).$1;

  (GlossJsonField?, GlossJsonNode?) _described(
    GlossJsonNode root,
    Object? json,
  ) {
    GlossJsonNode? node = root;
    Object? value = json;
    GlossJsonField? found;
    for (final Object step in steps) {
      switch (node) {
        case final GlossJsonObject object when step is String:
          final String? tag = object.discriminator == null
              ? null
              : switch (_child(value, object.discriminator!)) {
                  final String tag => tag,
                  _ => _tagOf(object),
                };
          found = object.field(step, tag: tag);
          node = found == null ? object.openKeyNode : found.node;
        case final GlossJsonArray array when step is int:
          node = array.item;
          found = null;
        default:
          return (null, null);
      }
      value = _child(value, step);
    }
    return (found, node);
  }

  /// The type that an object has while the file names none.
  static String? _tagOf(GlossJsonObject object) =>
      switch (object.field(object.discriminator!)?.defaultLiteral) {
        final String literal when literal.startsWith('"') => literal.substring(
          1,
          literal.length - 1,
        ),
        _ => null,
      };

  /// The shape of the value here, when it has one.
  GlossJsonNode? shape(GlossJsonNode root, Object? json) {
    if (text.isEmpty) return root;
    return _described(root, json).$2;
  }

  static final RegExp _odd = RegExp(r'[.\[\]"\\]');
  static const int _dot = 0x2e;
  static const int _open = 0x5b;

  static final Map<String, List<Object>> _known = <String, List<Object>>{};

  static List<Object> _stepsOf(String text) {
    final List<Object>? kept = _known[text];
    if (kept != null) return kept;
    final List<Object> steps = <Object>[];
    int at = 0;
    while (at < text.length) {
      if (text.codeUnitAt(at) == _dot) {
        at++;
        continue;
      }
      final (Object, int)? bracket = _bracketAt(text, at);
      if (bracket != null) {
        steps.add(bracket.$1);
        at += bracket.$2;
        continue;
      }
      final String name = _plainName(text.substring(at));
      if (name.isEmpty) break;
      steps.add(name);
      at += name.length;
    }
    if (_known.length > 4096) _known.clear();
    return _known[text] = List<Object>.unmodifiable(steps);
  }

  static String _plainName(String rest) {
    final int end = rest.indexOf(RegExp(r'[.\[]'));
    return end < 0 ? rest : rest.substring(0, end);
  }

  /// The longest name of [node] that [rest] starts with, so that `a.b.c`
  /// finds the key `a.b` where the file has one.
  static String? _longestName(String rest, Object? node) {
    if (node is! Map<String, Object?>) return null;
    String? longest;
    for (final String name in node.keys) {
      if (name.isEmpty || !rest.startsWith(name)) continue;
      if (name.length < rest.length) {
        final int next = rest.codeUnitAt(name.length);
        if (next != _dot && next != _open) continue;
      }
      if (longest == null || name.length > longest.length) longest = name;
    }
    return longest;
  }

  /// `[3]` or `["a.b"]` at [start], with its length.
  static (Object, int)? _bracketAt(String text, int start) {
    if (start >= text.length || text.codeUnitAt(start) != _open) return null;
    final RegExpMatch? match =
        _bracket.matchAsPrefix(text, start) as RegExpMatch?;
    if (match == null) return null;
    final String? index = match.group(1);
    final int length = match.end - start;
    if (index != null) return (int.parse(index), length);
    final String name = match
        .group(2)!
        .replaceAllMapped(RegExp(r'\\(.)'), (Match found) => found.group(1)!);
    return (name, length);
  }

  static final RegExp _bracket = RegExp(r'\[(?:(\d+)|"((?:[^"\\]|\\.)*)")\]');

  static Object? _child(Object? node, Object step) => switch ((node, step)) {
    (final Map<String, Object?> map, final String name) => map[name],
    (final List<Object?> list, final int index)
        when index >= 0 && index < list.length =>
      list[index],
    _ => null,
  };
}

/// A copy of [json] with [value] at [path]. Only what lies on the way is
/// copied. Null when something on the way has another shape.
Object? jsonWith(Object? json, JsonPath path, Object? value) =>
    _answer(_with(json, path.steps, 0, (Object? _) => value));

/// A copy of [json] without the name or the entry at [path].
Object? jsonWithout(Object? json, JsonPath path) {
  final Object? last = path.last;
  final JsonPath? above = path.parent;
  if (last == null || above == null) return null;
  return jsonChanged(
    json,
    above,
    (Object? holder) => switch ((holder, last)) {
      (final Map<String, Object?> map, final String name) =>
        Map<String, Object?>.of(map)..remove(name),
      (final List<Object?> list, final int index)
          when index >= 0 && index < list.length =>
        List<Object?>.of(list)..removeAt(index),
      _ => null,
    },
  );
}

/// A copy of [json] with the holder at [path] changed by [change]. A null
/// from it means that the holder has another shape, and then nothing is
/// answered.
Object? jsonChanged(
  Object? json,
  JsonPath path,
  Object? Function(Object? holder) change,
) => _answer(
  _with(json, path.steps, 0, (Object? holder) => change(holder) ?? _broken),
);

/// [holder] with its entry at [from] at the place [to]: a list, or a map whose
/// order counts. Null for anything else.
Object? jsonMoved(Object? holder, int from, int to) {
  List<T>? moved<T>(List<T> entries) => from < 0 || from >= entries.length
      ? null
      : (entries
          ..insert(to.clamp(0, entries.length - 1), entries.removeAt(from)));
  return switch (holder) {
    final List<Object?> list => moved(<Object?>[...list]),
    final Map<String, Object?> map => switch (moved(map.entries.toList())) {
      final List<MapEntry<String, Object?>> entries =>
        Map<String, Object?>.fromEntries(entries),
      null => null,
    },
    _ => null,
  };
}

const Object _broken = Object();

Object? _answer(Object? json) => identical(json, _broken) ? null : json;

Object? _with(
  Object? node,
  List<Object> steps,
  int at,
  Object? Function(Object? value) change,
) {
  if (at == steps.length) return change(node);
  switch (steps[at]) {
    case final String name:
      if (node is! Map<String, Object?>?) return _broken;
      final Object? next = _with(node?[name], steps, at + 1, change);
      if (identical(next, _broken)) return _broken;
      return <String, Object?>{...?node, name: next};
    case final int index:
      if (node is! List<Object?>?) return _broken;
      final int length = node?.length ?? 0;
      if (index < 0 || index > length) return _broken;
      final Object? next = _with(
        index < length ? node![index] : null,
        steps,
        at + 1,
        change,
      );
      if (identical(next, _broken)) return _broken;
      final List<Object?> copy = <Object?>[...?node];
      if (index == length) {
        copy.add(next);
      } else {
        copy[index] = next;
      }
      return copy;
  }
  return _broken;
}
