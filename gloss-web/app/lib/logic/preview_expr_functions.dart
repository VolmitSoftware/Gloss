/// Standard function library for the preview expression language.
///
/// Dart twin of the plugin's `ExprFunctions`: math, colour and string helpers,
/// dispatched by name over already-evaluated arguments. [previewStdFunction]
/// returns `null` for an unknown name so a [PExprScope] can resolve its own
/// context-specific names (`lang`, `count`, `occupied`, `item`) first and fall
/// back to this library.
///
/// Colours are the unsigned 32-bit ARGB value carried as a double, alpha in the
/// most significant byte. Channel maths goes through integer division and
/// remainder rather than shifts so the VM and the web agree above 2^31.
///
/// DOM-free: pure logic, runs on the VM under `dart test`.
library;

import 'dart:math' as math;

import 'java_numbers.dart';
import 'preview_expr.dart';
import 'text/font_measure.dart';
import 'text/glyph_sheet.dart';
import '../model/gloss_names.dart';

part 'expr/animated_text.dart';
part 'expr/pixel_text.dart';

final BigInt _javaLongMax = BigInt.parse('9223372036854775807');
final BigInt _javaLongMin = BigInt.parse('-9223372036854775808');
const double _javaLongMaxAsDouble = 9223372036854775807.0;
const double _javaLongMinAsDouble = -9223372036854775808.0;
const double _maxSafeIntegerAsDouble = 9007199254740992.0;

/// Every pure function shared by authored text and container-preview
/// expressions. Contexts add `lang`, inventory functions, PAPI and metrics.
const List<String> previewStandardFunctionNames = <String>[
  'clamp',
  'lerp',
  'min',
  'max',
  'floor',
  'ceil',
  'round',
  'abs',
  'mod',
  'sin',
  'cos',
  'pow',
  'smoothstep',
  'rgb',
  'argb',
  'alpha',
  'mix',
  'palette',
  'select',
  'number',
  'bar',
  'hex',
  'str',
  'fixed',
  'plain',
  'readable',
  'align',
  'marquee',
  'timeline',
  'typewriter',
  'flash',
  'wipe',
  'scanner',
  'scramble',
  'odometer',
  'wave',
  ..._pixelFunctionNames,
];

/// A scope that knows glyphs or the resource pack of the reader asks its own
/// [GlyphFunctions] first.
Object? previewStdFunction(String name, List<Object?> args) {
  switch (name) {
    case 'clamp':
      _requireCount(name, args, 3);
      return math.min(
        math.max(_numArg(name, args, 0), _numArg(name, args, 1)),
        _numArg(name, args, 2),
      );
    case 'lerp':
      _requireCount(name, args, 3);
      final double a = _numArg(name, args, 0);
      final double b = _numArg(name, args, 1);
      return a + (b - a) * _numArg(name, args, 2);
    case 'min':
      _requireCount(name, args, 2);
      return math.min(_numArg(name, args, 0), _numArg(name, args, 1));
    case 'max':
      _requireCount(name, args, 2);
      return math.max(_numArg(name, args, 0), _numArg(name, args, 1));
    case 'floor':
      return _oneNumArg(name, args).floorToDouble();
    case 'ceil':
      return _oneNumArg(name, args).ceilToDouble();
    case 'round':
      return previewRound(_oneNumArg(name, args));
    case 'abs':
      return _oneNumArg(name, args).abs();
    case 'mod':
      return _mod(name, args);
    case 'sin':
      return math.sin(_oneNumArg(name, args));
    case 'cos':
      return math.cos(_oneNumArg(name, args));
    case 'pow':
      _requireCount(name, args, 2);
      final double power = math
          .pow(_numArg(name, args, 0), _numArg(name, args, 1))
          .toDouble();
      if (!power.isFinite) {
        throw const PExprException(
          'pow result must be finite',
          previewNoPosition,
        );
      }
      return power;
    case 'smoothstep':
      _requireCount(name, args, 3);
      final double lower = _numArg(name, args, 0);
      final double upper = _numArg(name, args, 1);
      // Edges are checked before argument 3 is read, exactly like
      // `ExprFunctions.smoothstep`, so a call that is wrong in both ways
      // reports the same failure in both engines.
      if (lower == upper) {
        throw const PExprException(
          'smoothstep edges must differ',
          previewNoPosition,
        );
      }
      final double value = _numArg(name, args, 2);
      final double t = math.min(
        1.0,
        math.max(0.0, (value - lower) / (upper - lower)),
      );
      return t * t * (3.0 - 2.0 * t);
    case 'rgb':
      _requireCount(name, args, 3);
      return _packArgb(
        0xFF,
        _clampChannel(_numArg(name, args, 0)),
        _clampChannel(_numArg(name, args, 1)),
        _clampChannel(_numArg(name, args, 2)),
      );
    case 'argb':
      _requireCount(name, args, 4);
      return _packArgb(
        _clampChannel(_numArg(name, args, 0)),
        _clampChannel(_numArg(name, args, 1)),
        _clampChannel(_numArg(name, args, 2)),
        _clampChannel(_numArg(name, args, 3)),
      );
    case 'alpha':
      return _alpha(name, args);
    case 'mix':
      return _mix(name, args);
    case 'palette':
      return _palette(name, args);
    case 'select':
      return _select(name, args);
    case 'number':
      return _number(name, args);
    case 'bar':
      return _bar(name, args);
    case 'hex':
      return _hex(name, args);
    case 'str':
      _requireCount(name, args, 1);
      return previewStringify(args[0]);
    case 'fixed':
      return _fixed(name, args);
    case 'plain':
      _requireCount(name, args, 1);
      return _strArg(name, args, 0).replaceAll(_legacyCode, '');
    case 'readable':
      _requireCount(name, args, 1);
      return previewReadable(_strArg(name, args, 0));
    case 'align':
      return _align(name, args);
    case 'marquee':
      return _marquee(name, args);
    case 'timeline':
      return _timeline(name, args);
    case 'typewriter':
      return _typewriter(name, args);
    case 'flash':
      return _flash(name, args);
    case 'wipe':
      return _wipe(name, args);
    case 'scanner':
      return _scanner(name, args);
    case 'scramble':
      return _scramble(name, args);
    case 'odometer':
      return _odometer(name, args);
    case 'wave':
      return _wave(name, args);
    default:
      return const GlyphFunctions().call(name, args);
  }
}

String _align(String name, List<Object?> args) {
  _requireCount(name, args, 3);
  final String value = _strArg(name, args, 0);
  final double widthValue = _numArg(name, args, 1);
  if (widthValue != widthValue.roundToDouble() ||
      widthValue < 1 ||
      widthValue > 16384) {
    throw PExprException(
      '{function} argument 2 must be a whole number in [1, 16384]',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  final String mode = _strArg(name, args, 2).toLowerCase();
  final int remaining = math
      .max(0, widthValue.toInt() - _alignmentVisibleCodePoints(value))
      .toInt();
  final int leading = switch (mode) {
    'left' => 0,
    'center' => remaining ~/ 2,
    'middle' => remaining ~/ 2,
    'right' => remaining,
    _ => throw PExprException(
      "{function} argument 3 must be 'left', 'center', 'middle', or 'right'",
      previewNoPosition,
      <String, Object?>{'function': name},
    ),
  };
  return ' ' * leading + value + ' ' * (remaining - leading);
}

int _alignmentVisibleCodePoints(String value) {
  int visible = 0;
  int index = 0;
  while (index < value.length) {
    final int formattingLength = _alignmentFormattingLength(value, index);
    if (formattingLength > 0) {
      index += formattingLength;
      continue;
    }
    final int first = value.codeUnitAt(index);
    if (first >= 0xD800 &&
        first <= 0xDBFF &&
        index + 1 < value.length &&
        value.codeUnitAt(index + 1) >= 0xDC00 &&
        value.codeUnitAt(index + 1) <= 0xDFFF) {
      index += 2;
    } else {
      index++;
    }
    visible++;
  }
  return visible;
}

int _alignmentFormattingLength(String value, int index) {
  final String marker = value[index];
  if ((marker == '&' || marker == '§') && index + 1 < value.length) {
    final String code = value[index + 1].toLowerCase();
    if ('0123456789abcdefklmnor'.contains(code)) return 2;
    if ((code == 'x' || value[index + 1] == '#') &&
        index + 8 <= value.length &&
        _alignmentHex(value, index + 2, 6)) {
      return 8;
    }
    if (code == 'x' && index + 14 <= value.length) {
      for (int offset = 2; offset < 14; offset += 2) {
        if (value[index + offset] != marker ||
            !_alignmentHex(value, index + offset + 1, 1)) {
          return 0;
        }
      }
      return 14;
    }
  }
  if (marker == '[' &&
      index + 8 <= value.length &&
      value[index + 7] == ']' &&
      _alignmentHex(value, index + 1, 6)) {
    return 8;
  }
  return 0;
}

bool _alignmentHex(String value, int offset, int length) {
  for (int index = offset; index < offset + length; index++) {
    final int unit = value.codeUnitAt(index);
    if (!(unit >= 0x30 && unit <= 0x39 ||
        unit >= 0x41 && unit <= 0x46 ||
        unit >= 0x61 && unit <= 0x66)) {
      return false;
    }
  }
  return true;
}

// ---------------------------------------------------------------------------
// Math
// ---------------------------------------------------------------------------

/// `floorMod` semantics on doubles: `a - floor(a / b) * b`. A zero divisor
/// throws exactly like the `%` operator rather than producing NaN, so the two
/// remainder operations agree and both stay pinnable in the vector file.
double _mod(String name, List<Object?> args) {
  _requireCount(name, args, 2);
  final double a = _numArg(name, args, 0);
  final double b = _numArg(name, args, 1);
  if (b == 0.0) {
    throw const PExprException('division by zero', previewNoPosition);
  }
  return a - (a / b).floorToDouble() * b;
}

// ---------------------------------------------------------------------------
// Colour
// ---------------------------------------------------------------------------

double _alpha(String name, List<Object?> args) {
  _requireCount(name, args, 2);
  final int color = previewNarrowArgb(_numArg(name, args, 0));
  final int a = _clampChannel(_numArg(name, args, 1));
  return ((color % 0x1000000) + a * 0x1000000).toDouble();
}

/// Per-channel linear blend (including alpha): `round(a + (b - a) * t)` with
/// `t` clamped to [0, 1].
double _mix(String name, List<Object?> args) {
  _requireCount(name, args, 3);
  final int c1 = previewNarrowArgb(_numArg(name, args, 0));
  final int c2 = previewNarrowArgb(_numArg(name, args, 1));
  final double t = math.min(1.0, math.max(0.0, _numArg(name, args, 2)));
  return _packArgb(
    _mixChannel(_channel(c1, 0x1000000), _channel(c2, 0x1000000), t),
    _mixChannel(_channel(c1, 0x10000), _channel(c2, 0x10000), t),
    _mixChannel(_channel(c1, 0x100), _channel(c2, 0x100), t),
    _mixChannel(_channel(c1, 1), _channel(c2, 1), t),
  );
}

int _mixChannel(int a, int b, double t) =>
    previewRound(a + (b - a) * t).toInt();

/// One byte of an already-narrowed ARGB value; [divisor] is `1 << shift`.
int _channel(int argb, int divisor) => (argb ~/ divisor) % 256;

int _clampChannel(double value) =>
    previewRound(math.min(255.0, math.max(0.0, value))).toInt();

double _packArgb(int a, int r, int g, int b) =>
    (a * 0x1000000 + r * 0x10000 + g * 0x100 + b).toDouble();

// ---------------------------------------------------------------------------
// Lists / strings
// ---------------------------------------------------------------------------

/// Index is `(long) floor(index)` — a saturating cast in Java — wrapped into
/// range with `floorMod`.
double _palette(String name, List<Object?> args) {
  _requireCount(name, args, 2);
  final Object? listArg = args[0];
  if (listArg is! List<Object?>) {
    throw PExprException(
      '{function} argument 1 must be a list',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  if (listArg.isEmpty) {
    throw PExprException(
      '{function} list must not be empty',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  final int index = _floorModSignedLong(_numArg(name, args, 1), listArg.length);
  final Object? item = listArg[index];
  if (item is! double) {
    throw PExprException(
      '{function} list entries must be numbers',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  return item;
}

Object? _select(String name, List<Object?> args) {
  _requireCount(name, args, 2);
  final Object? listArg = args[0];
  if (listArg is! List<Object?>) {
    throw PExprException(
      '{function} argument 1 must be a list',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  if (listArg.isEmpty) {
    throw PExprException(
      '{function} list must not be empty',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  final int index = _floorModSignedLong(_numArg(name, args, 1), listArg.length);
  return listArg[index];
}

double _number(String name, List<Object?> args) {
  _requireCount(name, args, 1);
  final Object? value = args[0];
  if (value is double) return value;
  if (value is! String) {
    throw PExprException(
      '{function} argument 1 must be a number or string',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  final String plain = value
      .replaceAll(RegExp(r'[&§][0-9A-Fa-fK-Ok-oRr]'), '')
      .replaceAll(',', '');
  final Match? match = RegExp(r'[-+]?(?:\d+(?:\.\d*)?|\.\d+)')
      .firstMatch(plain);
  if (match == null) {
    throw PExprException(
      '{function} could not find a number',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  return double.parse(match.group(0)!);
}

String _bar(String name, List<Object?> args) {
  _requireCount(name, args, 5);
  final double value = _numArg(name, args, 0);
  final double maximum = _numArg(name, args, 1);
  final double widthValue = _numArg(name, args, 2);
  if (maximum <= 0) {
    throw PExprException(
      '{function} argument 2 must be greater than zero',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  if (widthValue != widthValue.roundToDouble() ||
      widthValue < 1 ||
      widthValue > 64) {
    throw PExprException(
      '{function} argument 3 must be a whole number in [1, 64]',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  final int width = widthValue.toInt();
  final int count = previewRound(
    math.min(1.0, math.max(0.0, value / maximum)) * width,
  ).toInt();
  return _strArg(name, args, 3) * count +
      _strArg(name, args, 4) * (width - count);
}

String _hex(String name, List<Object?> args) {
  _requireCount(name, args, 1);
  final int color = previewNarrowArgb(_numArg(name, args, 0)) & 0xFFFFFF;
  return '[${color.toRadixString(16).padLeft(6, '0').toUpperCase()}]';
}

String _fixed(String name, List<Object?> args) {
  _requireCount(name, args, 2);
  final double x = _numArg(name, args, 0);
  final double digitsArg = _numArg(name, args, 1);
  // digits must be a whole number in [0, 20]: negative/fractional precision is
  // meaningless to String.format, and >20 is a RangeError in Dart's
  // toStringAsFixed, so the shared range keeps both engines identical.
  if (digitsArg != digitsArg.roundToDouble() ||
      digitsArg < 0 ||
      digitsArg > 20) {
    throw PExprException(
      '{function} argument 2 (digits) must be a whole number in [0, 20]',
      previewNoPosition,
      <String, Object?>{'function': name},
    );
  }
  return javaFixed(x, digitsArg.toInt());
}

/// Legacy colour/format codes: `&` followed by a colour digit, a format letter,
/// or reset. Everything else beginning with `&` is left alone.
final RegExp _legacyCode = RegExp(r'&[0-9A-Fa-fK-Ok-oRr]');

/// Turns an enum-style id into display text: `IRON_ORE` becomes `Iron Ore`.
///
/// Registry namespaces are omitted and separators collapse to one space.
/// Joining words stay lowercase after the first word.
String previewReadable(String value) => glossReadableName(value);

// ---------------------------------------------------------------------------
// Argument helpers
// ---------------------------------------------------------------------------

double _oneNumArg(String name, List<Object?> args) {
  _requireCount(name, args, 1);
  return _numArg(name, args, 0);
}

void _requireCount(String name, List<Object?> args, int count) {
  if (args.length != count) {
    throw PExprException(
      'Required argument count for {function}: {count}; received: {actual}',
      previewNoPosition,
      <String, Object?>{
        'function': name,
        'count': count,
        'actual': args.length,
      },
    );
  }
}

double _numArg(String name, List<Object?> args, int index) {
  final Object? value = args[index];
  if (value is double) {
    return value;
  }
  throw PExprException(
    '{function} argument {index} must be a number',
    previewNoPosition,
    <String, Object?>{'function': name, 'index': index + 1},
  );
}

String _strArg(String name, List<Object?> args, int index) {
  final Object? value = args[index];
  if (value is String) {
    return value;
  }
  throw PExprException(
    '{function} argument {index} must be a string',
    previewNoPosition,
    <String, Object?>{'function': name, 'index': index + 1},
  );
}
