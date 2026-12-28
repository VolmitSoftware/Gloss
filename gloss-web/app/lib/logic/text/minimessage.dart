part of '../mc_text.dart';

// ---------------------------------------------------------------------------
// Stage 2 - tokenizing
// ---------------------------------------------------------------------------

sealed class _Node {
  const _Node();
}

class _TextNode extends _Node {
  const _TextNode(this.text);

  final String text;
}

class _TagNode extends _Node {
  const _TagNode({
    required this.raw,
    required this.name,
    required this.args,
    required this.closing,
  });

  /// The tag exactly as written, used when it turns out to be unknown.
  final String raw;

  /// Lowercased tag name with the arguments stripped.
  final String name;

  final List<String> args;
  final bool closing;

  /// Lowercased `name:arg:arg`, the key MiniMessage matches closing tags on.
  String get key =>
      args.isEmpty ? name : '$name:${args.join(':')}'.toLowerCase();
}

final RegExp _tagNamePattern = RegExp(r'^[a-z0-9_#!./-]+$');
final RegExp _whitespacePattern = RegExp(r'\s');

List<_Node> _tokenize(String input) {
  final List<_Node> out = <_Node>[];
  final StringBuffer text = StringBuffer();
  int i = 0;
  while (i < input.length) {
    if (input.codeUnitAt(i) == 0x3C) {
      final _TagNode? tag = _readTag(input, i);
      if (tag != null) {
        if (text.isNotEmpty) {
          out.add(_TextNode(text.toString()));
          text.clear();
        }
        out.add(tag);
        i += tag.raw.length;
        continue;
      }
    }
    text.write(input[i]);
    i++;
  }
  if (text.isNotEmpty) {
    out.add(_TextNode(text.toString()));
  }
  return out;
}

_TagNode? _readTag(String input, int start) {
  final int end = input.indexOf('>', start + 1);
  if (end < 0) {
    return null;
  }
  String inner = input.substring(start + 1, end);
  if (inner.isEmpty || inner.contains('<')) {
    return null;
  }
  final bool closing = inner.startsWith('/');
  if (closing) {
    inner = inner.substring(1);
  }
  if (inner.isEmpty) {
    return null;
  }
  final List<String> parts = inner.split(':');
  final String name = parts.first.toLowerCase();
  if (!_tagNamePattern.hasMatch(name)) {
    return null;
  }
  final List<String> args = parts.sublist(1);
  for (final String arg in args) {
    if (arg.isEmpty || arg.contains(_whitespacePattern)) {
      return null;
    }
  }
  return _TagNode(
    raw: input.substring(start, end + 1),
    name: name,
    args: args,
    closing: closing,
  );
}

// ---------------------------------------------------------------------------
// Stage 3 - tag classification
// ---------------------------------------------------------------------------

enum _Deco { bold, italic, underlined, strikethrough, obfuscated }

const Map<String, _Deco> _decorationTags = <String, _Deco>{
  'bold': _Deco.bold,
  'b': _Deco.bold,
  'italic': _Deco.italic,
  'em': _Deco.italic,
  'i': _Deco.italic,
  'underlined': _Deco.underlined,
  'u': _Deco.underlined,
  'strikethrough': _Deco.strikethrough,
  'st': _Deco.strikethrough,
  'obfuscated': _Deco.obfuscated,
  'obf': _Deco.obfuscated,
};

const Set<String> _colorTagNames = <String>{'color', 'colour', 'c'};
const String _gradientTag = 'gradient';
const String _rainbowTag = 'rainbow';
const String _resetTag = 'reset';
const String _fontTag = 'font';

/// Replaces every unrecognised tag with the literal text MiniMessage would
/// leave behind, recording one warning per distinct problem.
List<_Node> _classify(List<_Node> nodes, Set<String> warnings) {
  final List<_Node> out = <_Node>[];
  for (final _Node node in nodes) {
    if (node is! _TagNode) {
      out.add(node);
      continue;
    }
    if (_isKnownTag(node)) {
      out.add(node);
      continue;
    }
    warnings.add(_unknownTagWarning(node));
    out.add(_TextNode(node.raw));
  }
  return out;
}

bool _isKnownTag(_TagNode tag) {
  if (tag.closing) {
    return tag.name == _gradientTag ||
        tag.name == _rainbowTag ||
        tag.name == _resetTag ||
        tag.name == _fontTag ||
        _colorTagNames.contains(tag.name) ||
        _decorationTags.containsKey(tag.name) ||
        mcNamedColor(tag.name) != null ||
        _parseHex(tag.name) != null;
  }
  if (tag.name == _resetTag && tag.args.isEmpty) {
    return true;
  }
  return _resolveOpen(tag) != null;
}

String _unknownTagWarning(_TagNode tag) {
  return huiText(
    'Unknown tag {tag} renders as literal text.',
    <String, Object?>{'tag': tag.raw},
  );
}

// ---------------------------------------------------------------------------
// Stage 4 - colours and gradients
// ---------------------------------------------------------------------------

int? _parseHex(String value) {
  if (!value.startsWith('#')) {
    return null;
  }
  final String digits = value.substring(1);
  if (digits.length == 3) {
    final int? short = int.tryParse(digits, radix: 16);
    if (short == null) {
      return null;
    }
    final int r = (short >> 8) & 0xF;
    final int g = (short >> 4) & 0xF;
    final int b = short & 0xF;
    return (r * 0x11) << 16 | (g * 0x11) << 8 | (b * 0x11);
  }
  if (digits.length != 6) {
    return null;
  }
  return int.tryParse(digits, radix: 16);
}

int? _parseColorArg(String value) =>
    value.startsWith('#') ? _parseHex(value) : mcNamedColor(value);

int _lerpRgb(int from, int to, double t) {
  final double clamped = t < 0 ? 0 : (t > 1 ? 1 : t);
  final int r = _lerpChannel((from >> 16) & 0xFF, (to >> 16) & 0xFF, clamped);
  final int g = _lerpChannel((from >> 8) & 0xFF, (to >> 8) & 0xFF, clamped);
  final int b = _lerpChannel(from & 0xFF, to & 0xFF, clamped);
  return r << 16 | g << 8 | b;
}

int _lerpChannel(int from, int to, double t) =>
    (from + t * (to - from)).round();

class _GradientRun {
  _GradientRun(this.stops, this.phase);

  final List<int> stops;
  final double phase;

  /// Characters inside the gradient's scope, resolved when it is opened.
  int total = 0;

  /// Characters already emitted inside the gradient.
  int index = 0;

  int colorAt(int position) {
    double t = total <= 1 ? 0.0 : position / (total - 1);
    if (phase != 0) {
      t = (t + phase) % 1.0;
      if (t < 0) {
        t += 1.0;
      }
    }
    if (t <= 0) {
      return stops.first;
    }
    if (t >= 1) {
      return stops.last;
    }
    final double scaled = t * (stops.length - 1);
    int segment = scaled.floor();
    if (segment >= stops.length - 1) {
      segment = stops.length - 2;
    }
    return _lerpRgb(stops[segment], stops[segment + 1], scaled - segment);
  }
}

final class _RainbowRun extends _GradientRun {
  _RainbowRun({required int phase, required this.reversed})
    : super(const <int>[
        0xFF0000,
        0xFFFF00,
        0x00FF00,
        0x00FFFF,
        0x0000FF,
        0xFF00FF,
        0xFF0000,
      ], phase / 10);

  final bool reversed;

  @override
  int colorAt(int position) {
    final int index = reversed ? total - 1 - position : position;
    final double hue = (index / (total < 1 ? 1 : total) + phase) % 1.0;
    final double scaled = hue * 6;
    final int segment = scaled.floor();
    return _lerpRgb(stops[segment], stops[segment + 1], scaled - segment);
  }
}

_GradientRun? _buildGradient(List<String> args) {
  List<String> colorArgs = args;
  double phase = 0;
  if (args.isNotEmpty && _parseColorArg(args.last) == null) {
    final double? parsed = double.tryParse(args.last);
    if (parsed == null) {
      return null;
    }
    phase = parsed.clamp(-1.0, 1.0);
    colorArgs = args.sublist(0, args.length - 1);
  }
  List<int> stops = <int>[];
  for (final String arg in colorArgs) {
    final int? color = _parseColorArg(arg);
    if (color == null) {
      return null;
    }
    stops.add(color);
  }
  if (stops.isEmpty) {
    stops = <int>[0xFFFFFF, 0x000000];
  }
  if (stops.length < 2) {
    return null;
  }
  if (phase < 0) {
    phase = 1 + phase;
    stops = stops.reversed.toList();
  }
  return _GradientRun(stops, phase);
}

// ---------------------------------------------------------------------------
// Stage 5 - rendering
// ---------------------------------------------------------------------------

class _Frame {
  _Frame({required this.key, this.color, this.gradient, this.deco, this.font});

  final String key;
  final int? color;
  final _GradientRun? gradient;
  final _Deco? deco;
  final String? font;
}

class _Style {
  const _Style({
    required this.rgb,
    required this.bold,
    required this.italic,
    required this.underlined,
    required this.strikethrough,
    required this.obfuscated,
    required this.font,
  });

  final int rgb;
  final bool bold;
  final bool italic;
  final bool underlined;
  final bool strikethrough;
  final bool obfuscated;
  final String? font;

  @override
  bool operator ==(Object other) =>
      other is _Style &&
      other.rgb == rgb &&
      other.bold == bold &&
      other.italic == italic &&
      other.underlined == underlined &&
      other.strikethrough == strikethrough &&
      other.obfuscated == obfuscated &&
      other.font == font;

  @override
  int get hashCode => Object.hash(
    rgb,
    bold,
    italic,
    underlined,
    strikethrough,
    obfuscated,
    font,
  );
}

_Frame? _resolveOpen(_TagNode tag) {
  if (tag.name == _rainbowTag && tag.args.length <= 1) {
    String argument = tag.args.isEmpty ? '' : tag.args.first;
    final bool reversed = argument.startsWith('!');
    if (reversed) argument = argument.substring(1);
    final int? phase = argument.isEmpty ? 0 : int.tryParse(argument);
    return phase == null
        ? null
        : _Frame(
            key: tag.key,
            gradient: _RainbowRun(phase: phase, reversed: reversed),
          );
  }

  if (tag.args.isEmpty) {
    final int? named = mcNamedColor(tag.name);
    if (named != null) {
      return _Frame(key: tag.key, color: named);
    }
    final int? hex = _parseHex(tag.name);
    if (hex != null) {
      return _Frame(key: tag.key, color: hex);
    }
    final _Deco? deco = _decorationTags[tag.name];
    if (deco != null) {
      return _Frame(key: tag.key, deco: deco);
    }
    if (tag.name == _gradientTag) {
      final _GradientRun? gradient = _buildGradient(const <String>[]);
      return gradient == null ? null : _Frame(key: tag.key, gradient: gradient);
    }
    return null;
  }
  if (_colorTagNames.contains(tag.name) && tag.args.length == 1) {
    final int? color = _parseColorArg(tag.args.first);
    return color == null ? null : _Frame(key: tag.key, color: color);
  }
  if (tag.name == _gradientTag) {
    final _GradientRun? gradient = _buildGradient(tag.args);
    return gradient == null ? null : _Frame(key: tag.key, gradient: gradient);
  }
  if (tag.name == _fontTag) {
    return switch (tag.args) {
      [final String name] => _Frame(key: tag.key, font: 'minecraft:$name'),
      [final String space, final String name] => _Frame(
        key: tag.key,
        font: '$space:$name',
      ),
      _ => null,
    };
  }
  return null;
}

/// MiniMessage's `TokenParser.tagCloses`: exact match, or a prefix that ends on
/// an argument separator (`</color>` closes `<color:red>`).
bool _tagCloses(String closeKey, String openKey) =>
    closeKey == openKey ||
    (closeKey.length < openKey.length &&
        openKey.codeUnitAt(closeKey.length) == 0x3A &&
        openKey.startsWith(closeKey));

_Style _resolveStyle(List<_Frame> stack, int defaultColor) {
  int rgb = defaultColor;
  bool bold = false;
  bool italic = false;
  bool underlined = false;
  bool strikethrough = false;
  bool obfuscated = false;
  String? font;
  for (final _Frame frame in stack) {
    font = frame.font ?? font;
    if (frame.color != null) {
      rgb = frame.color!;
    }
    final _GradientRun? gradient = frame.gradient;
    if (gradient != null) {
      rgb = gradient.colorAt(gradient.index);
    }
    switch (frame.deco) {
      case _Deco.bold:
        bold = true;
      case _Deco.italic:
        italic = true;
      case _Deco.underlined:
        underlined = true;
      case _Deco.strikethrough:
        strikethrough = true;
      case _Deco.obfuscated:
        obfuscated = true;
      case null:
        break;
    }
  }
  return _Style(
    rgb: rgb,
    bold: bold,
    italic: italic,
    underlined: underlined,
    strikethrough: strikethrough,
    obfuscated: obfuscated,
    font: font == 'minecraft:default' ? null : font,
  );
}

/// Characters a gradient will colour: everything up to its own closing tag, a
/// `<reset>`, the close of an enclosing tag, or the end of the line.
int _countGradientChars(
  List<_Node> nodes,
  int openIndex,
  List<String> ancestorKeys,
) {
  int depth = 0;
  int count = 0;
  for (int i = openIndex + 1; i < nodes.length; i++) {
    final _Node node = nodes[i];
    if (node is _TextNode) {
      count += node.text.runes.length;
      continue;
    }
    final _TagNode tag = node as _TagNode;
    if (!tag.closing && tag.name == _resetTag) {
      break;
    }
    if (tag.name == _gradientTag || tag.name == _rainbowTag) {
      if (!tag.closing) {
        depth++;
        continue;
      }
      if (depth == 0) {
        break;
      }
      depth--;
      continue;
    }
    if (tag.closing &&
        depth == 0 &&
        ancestorKeys.any((String key) => _tagCloses(tag.key, key))) {
      break;
    }
  }
  return count;
}

List<McSpan> _render(
  List<_Node> nodes,
  Set<String> warnings,
  int defaultColor,
) {
  final List<_Frame> stack = <_Frame>[];
  final List<McSpan> spans = <McSpan>[];
  final StringBuffer buffer = StringBuffer();
  _Style? current;

  void flush() {
    if (buffer.isEmpty) {
      return;
    }
    final _Style style = current!;
    spans.add(
      McSpan(
        text: buffer.toString(),
        rgb: style.rgb,
        bold: style.bold,
        italic: style.italic,
        underlined: style.underlined,
        strikethrough: style.strikethrough,
        obfuscated: style.obfuscated,
        font: style.font,
      ),
    );
    buffer.clear();
  }

  void emit(String text, _Style style) {
    if (current == null || current != style) {
      flush();
      current = style;
    }
    buffer.write(text);
  }

  void writeText(String text) {
    if (text.isEmpty) {
      return;
    }
    if (!stack.any((_Frame frame) => frame.gradient != null)) {
      emit(text, _resolveStyle(stack, defaultColor));
      return;
    }
    for (final int rune in text.runes) {
      emit(String.fromCharCode(rune), _resolveStyle(stack, defaultColor));
      for (final _Frame frame in stack) {
        final _GradientRun? gradient = frame.gradient;
        if (gradient != null) {
          gradient.index++;
        }
      }
    }
  }

  for (int i = 0; i < nodes.length; i++) {
    final _Node node = nodes[i];
    if (node is _TextNode) {
      writeText(node.text);
      continue;
    }
    final _TagNode tag = node as _TagNode;
    if (!tag.closing && tag.name == _resetTag) {
      stack.clear();
      continue;
    }
    if (tag.closing) {
      final int index = stack.lastIndexWhere(
        (_Frame frame) => _tagCloses(tag.key, frame.key),
      );
      if (index < 0) {
        // MiniMessage prints a closing tag that closes nothing.
        warnings.add(
          huiText(
            'Closing tag {tag} has no matching opening tag.',
            <String, Object?>{'tag': tag.raw},
          ),
        );
        writeText(tag.raw);
        continue;
      }
      stack.removeRange(index, stack.length);
      continue;
    }
    final _Frame? frame = _resolveOpen(tag);
    if (frame == null) {
      continue;
    }
    final _GradientRun? gradient = frame.gradient;
    if (gradient != null) {
      gradient.total = _countGradientChars(
        nodes,
        i,
        stack.map((_Frame f) => f.key).toList(growable: false),
      );
    }
    stack.add(frame);
  }

  flush();
  return List<McSpan>.unmodifiable(spans);
}
