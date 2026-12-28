import 'dart:math' as math;

import 'package:gloss_editor/logic/viewport_math.dart';
import 'package:gloss_editor/stage/brush.dart';
import 'package:gloss_editor/stage/stage_palette.dart';
import 'package:gloss_editor/stage/stage_pictures.dart';
import 'package:gloss_editor/state/editor_store.dart' show HuiBackdropMode;

import 'memory_host.dart' show MemoryPicture;

/// Keeps what a stage painted, one line for each call, with the fill or the
/// stroke that was set. A letter is as wide as [letterWidth] of its size.
final class RecordingBrush extends Brush {
  RecordingBrush({
    HuiViewport? viewport,
    StagePalette? palette,
    double width = 800,
    double height = 600,
  }) : super(
         viewport: viewport ?? HuiViewport(widthPx: width, heightPx: height),
         palette:
             palette ??
             StagePalette.resolve(HuiBackdropMode.dark, pageIsLight: false),
       );

  static const double letterWidth = 0.5;

  final List<String> calls = <String>[];

  /// The texts in the order they were painted.
  final List<String> texts = <String>[];

  /// The size of each of them.
  final List<double> textSizes = <double>[];

  /// How many [save] still wait for their [restore].
  int depth = 0;

  String _fill = '#000000';
  String _stroke = '#000000';
  double _fontSize = 10;

  /// The calls whose name is [name].
  List<String> of(String name) => <String>[
    for (final String call in calls)
      if (call.startsWith('$name ')) call,
  ];

  static String _n(double value) {
    final String text = value.toStringAsFixed(2);
    return text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
  }

  void _add(String name, List<double> values, [String? rest]) => calls.add(
    <String>[
      name,
      for (final double value in values) _n(value),
      ?rest,
    ].join(' '),
  );

  @override
  void save() => depth++;

  @override
  void restore() => depth--;

  @override
  void translate(double x, double y) => _add('translate', <double>[x, y]);

  @override
  void scale(double x, double y) => _add('scale', <double>[x, y]);

  @override
  void clipPx(double x, double y, double width, double height) =>
      _add('clip', <double>[x, y, width, height]);

  @override
  set fill(String color) => _fill = color;

  @override
  set stroke(String color) => _stroke = color;

  @override
  set alpha(double value) => _add('alpha', <double>[value]);

  @override
  set lineWidth(double value) => _add('lineWidth', <double>[value]);

  @override
  set smoothing(bool value) => calls.add('smoothing $value');

  @override
  void dash(List<double> pattern, {double offset = 0}) =>
      _add('dash', <double>[...pattern, offset]);

  @override
  void shadow(String color, {double blur = 0, double x = 0, double y = 0}) =>
      _add('shadow', <double>[blur, x, y], color);

  @override
  void clear() => calls.add('clear');

  @override
  void fillRectPx(double x, double y, double width, double height) =>
      _add('fillRect', <double>[x, y, width, height], _fill);

  @override
  void strokeRectPx(double x, double y, double width, double height) =>
      _add('strokeRect', <double>[x, y, width, height], _stroke);

  @override
  void roundedRectPx(
    double x,
    double y,
    double width,
    double height,
    double radius, {
    bool stroked = false,
  }) => _add('roundedRect', <double>[
    x,
    y,
    width,
    height,
    radius,
  ], stroked ? _stroke : _fill);

  @override
  void linePx(double x1, double y1, double x2, double y2) =>
      _add('line', <double>[x1, y1, x2, y2], _stroke);

  @override
  void circlePx(
    double x,
    double y,
    double radius, {
    double from = 0,
    double to = 2 * math.pi,
    bool stroked = false,
  }) => _add('circle', <double>[x, y, radius], stroked ? _stroke : _fill);

  @override
  void image(
    StagePicture picture,
    double x,
    double y,
    double width,
    double height, {
    ({double x, double y, double width, double height})? part,
  }) => _add(
    'image',
    <double>[
      x,
      y,
      width,
      height,
      if (part != null) ...<double>[part.x, part.y, part.width, part.height],
    ],
    picture is MemoryPicture ? picture.name : null,
  );

  @override
  void setUiFont(double sizePx, {bool bold = false}) => _fontSize = sizePx;

  @override
  void setMinecraftFont(
    double sizePx, {
    bool bold = false,
    bool italic = false,
  }) => _fontSize = sizePx;

  @override
  double measure(String text) => text.length * _fontSize * letterWidth;

  @override
  void fillTextPx(String text, double x, double y) {
    texts.add(text);
    textSizes.add(_fontSize);
    _add('text', <double>[x, y], '$_fill $text');
  }

  @override
  set textAlign(BrushAlign value) => calls.add('textAlign ${value.name}');

  @override
  set textBaseline(BrushBaseline value) =>
      calls.add('textBaseline ${value.name}');
}
