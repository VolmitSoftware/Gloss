part of '../preview_expr_functions.dart';

const List<String> _pixelFunctionNames = <String>[
  'glyph',
  'overlay',
  'shift',
  'at',
  'meter',
  'px',
  'pxWidth',
  'pxPad',
  'pxAlign',
  'column',
];

/// The functions that place text by the pixel: `PixelFunctions.java` and
/// `LayoutFunctions.java`.
final class GlyphFunctions {
  const GlyphFunctions({this.sheet = const GlyphSheet(), this.loaded = false});

  final GlyphSheet sheet;

  /// Whether the reader has the resource pack, `pack.loaded`.
  final bool loaded;

  /// Null for a name that is none of them.
  Object? call(String name, List<Object?> args) {
    switch (name) {
      case 'glyph':
        _requireCount(name, args, 1);
        return _shown(sheet.glyphs[_strArg(name, args, 0)]);
      case 'overlay':
        _requireCount(name, args, 1);
        return _shown(sheet.overlays[_strArg(name, args, 0)]);
      case 'shift':
        _requireCount(name, args, 1);
        return loaded
            ? sheet.shift(_wholeArg(name, args, 0, least: -4096, most: 4096))
            : '';
      case 'at':
        _requireCount(name, args, 2);
        final int px = _wholeArg(name, args, 0, least: -4096, most: 4096);
        final String text = _strArg(name, args, 1);
        return loaded
            ? '${sheet.shift(px)}$text${sheet.shift(-(px + _width(text)))}'
            : text;
      case 'meter':
        return _meter(args);
      case 'px' || 'pxWidth':
        _requireCount(name, args, 1);
        return _width(_strArg(name, args, 0)).toDouble();
      case 'pxPad':
        _requireCount(name, args, 2);
        final String text = _strArg(name, args, 0);
        return text + _pad(_wholeArg(name, args, 1) - _width(text));
      case 'pxAlign':
        _requireCount(name, args, 3);
        return _aligned(
          _strArg(name, args, 0),
          _wholeArg(name, args, 1),
          _strArg(name, args, 2),
        );
      case 'column':
        return _column(args);
    }
    return null;
  }

  int _width(String text) => fontTextWidth(text, own: sheet.advances);

  String _shown(SheetGlyph? glyph) => glyph == null
      ? ''
      : loaded
      ? glyph.tagged(const <int>[0])
      : glyph.fallback;

  String _meter(List<Object?> args) {
    _requireCount('meter', args, 3);
    final String id = _strArg('meter', args, 0);
    final double value = _numArg('meter', args, 1);
    final double most = _numArg('meter', args, 2);
    if (most <= 0) {
      throw const PExprException(
        '{function} argument {index} must be greater than zero',
        previewNoPosition,
        <String, Object?>{'function': 'meter', 'index': 3},
      );
    }
    final SheetGlyph? glyph = sheet.glyphs[id];
    if (glyph == null) return '';
    final int frames = glyph.letters.length;
    final int full = javaRound(javaClamp(value / most, 0, 1) * frames);
    if (!loaded) return glyph.fallback * full;
    return glyph.tagged(<int>[
      for (int at = 0; at < frames; at++) at < full ? frames - 1 : 0,
    ]);
  }

  String _column(List<Object?> args) {
    _requireCount('column', args, 3);
    final List<Object?> cells = _listArg('column', args, 0);
    final List<Object?> widths = _listArg('column', args, 1);
    final List<Object?> sides = _listArg('column', args, 2);
    if (widths.length < cells.length) {
      throw const PExprException(
        'column needs a width for each cell',
        previewNoPosition,
      );
    }
    return <String>[
      for (int at = 0; at < cells.length; at++)
        _aligned(
          previewStringify(cells[at]),
          _wholeArg('column', widths, at),
          at < sides.length ? previewStringify(sides[at]) : 'left',
        ),
    ].join();
  }

  String _aligned(String text, int width, String side) {
    final int rest = width - _width(text);
    return switch (side.toLowerCase()) {
      'left' => text + _pad(rest),
      'right' => _pad(rest) + text,
      'center' || 'middle' => _pad(rest ~/ 2) + text + _pad(rest - rest ~/ 2),
      _ => throw const PExprException(
        "{function} argument 3 must be 'left', 'center', 'middle', or 'right'",
        previewNoPosition,
        <String, Object?>{'function': 'pxAlign'},
      ),
    };
  }

  String _pad(int px) {
    if (px <= 0) return '';
    final String exact = loaded ? sheet.shift(px) : '';
    return exact.isEmpty ? ' ' * javaRound(px / 4) : exact;
  }
}

int _wholeArg(
  String name,
  List<Object?> args,
  int index, {
  int least = 0,
  int most = 16384,
}) {
  final double value = _numArg(name, args, index);
  if (value != value.truncateToDouble() || value < least || value > most) {
    throw PExprException(
      '{function} argument {index} must be a whole number from {least} to {most}',
      previewNoPosition,
      <String, Object?>{
        'function': name,
        'index': index + 1,
        'least': least,
        'most': most,
      },
    );
  }
  return value.toInt();
}

List<Object?> _listArg(String name, List<Object?> args, int index) {
  final Object? value = args[index];
  if (value is List<Object?>) return value;
  throw PExprException(
    '{function} argument {index} must be a list',
    previewNoPosition,
    <String, Object?>{'function': name, 'index': index + 1},
  );
}
