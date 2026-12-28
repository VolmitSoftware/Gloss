import 'dart:math' as math;

import 'java_numbers.dart';

enum DialogKind {
  notice,
  confirmation,
  multiAction;

  static DialogKind of(Object? written) => switch ('$written'.toLowerCase()) {
    'confirmation' => confirmation,
    'multi_action' => multiAction,
    _ => notice,
  };
}

/// A `dialog` action with what the plugin takes for everything that is not
/// written: `DialogActionData`.
final class DialogForm {
  const DialogForm._({
    required this.kind,
    required this.title,
    required this.body,
    required this.inputs,
    required this.buttons,
    required this.exit,
    required this.columns,
    required this.escape,
    required this.timeoutTicks,
    required this.onTimeout,
  });

  factory DialogForm.of(Map<String, Object?> action) {
    final DialogKind kind = DialogKind.of(action['kind']);
    final List<DialogButton> buttons = <DialogButton>[
      for (final Map<String, Object?> button in _maps(action['buttons']))
        DialogButton._(button),
    ];
    return DialogForm._(
      kind: kind,
      title: _text(action['title']) ?? '',
      body: <({String text, int width})>[
        for (final Map<String, Object?> body in _maps(action['body']))
          (
            text: _text(body['text']) ?? '',
            width: _whole(body['width'], 200, 1024),
          ),
      ],
      inputs: <DialogInput>[
        for (final Map<String, Object?> input in _maps(action['inputs']))
          DialogInput.of(input),
      ],
      buttons: buttons.isEmpty
          ? <DialogButton>[DialogButton._(const <String, Object?>{})]
          : buttons,
      exit: switch (action['exitButton']) {
        final Map<String, Object?> button when kind == DialogKind.multiAction =>
          DialogButton._(button),
        _ => null,
      },
      columns: _whole(action['columns'], 2, 64),
      escape: action['escape'] != false,
      timeoutTicks: _whole(action['timeoutTicks'], 1200, 72000),
      onTimeout: action['onTimeout'],
    );
  }

  final DialogKind kind;
  final String title;
  final List<({String text, int width})> body;
  final List<DialogInput> inputs;
  final List<DialogButton> buttons;
  final DialogButton? exit;
  final int columns, timeoutTicks;
  final bool escape;
  final Object? onTimeout;

  /// The button that the client presses for Escape: `Dialog.onCancel`.
  DialogButton? get cancel => switch (kind) {
    DialogKind.notice => buttons.first,
    DialogKind.confirmation => buttons.last,
    DialogKind.multiAction => exit,
  };

  static Iterable<Map<String, Object?>> _maps(Object? list) =>
      list is List<Object?>
      ? list.whereType<Map<String, Object?>>()
      : const <Map<String, Object?>>[];
}

String? _text(Object? value) => value is String ? value : null;

int _whole(Object? value, int fallback, int most) =>
    value is num && value.isFinite ? value.toInt().clamp(1, most) : fallback;

final class DialogButton {
  DialogButton._(Map<String, Object?> button)
    : label = _text(button['label']) ?? 'OK',
      tooltip = _text(button['tooltip']),
      width = _whole(button['width'], 150, 1024),
      actions = button['actions'];

  final String label;
  final String? tooltip;
  final int width;
  final Object? actions;
}

sealed class DialogInput {
  DialogInput(Map<String, Object?> input)
    : key = _text(input['key']) ?? '',
      label = _text(input['label']) ?? _text(input['key']) ?? '',
      width = _whole(input['width'], 200, 1024);

  factory DialogInput.of(Map<String, Object?> input) =>
      switch ('${input['type']}'.toLowerCase()) {
        'boolean' => DialogCheck._(input),
        'single_option' => DialogChoice._(input),
        'number_range' => DialogNumber._(input),
        _ => DialogTyped._(input),
      };

  final String key, label;
  final int width;
}

final class DialogTyped extends DialogInput {
  DialogTyped._(super.input)
    : labelVisible = input['labelVisible'] != false,
      initial = _text(input['initial']) ?? '',
      most = _whole(input['maxLength'], 32, 4096),
      lines = switch (input['maxLines']) {
        final num lines when lines.isFinite => lines.toInt().clamp(1, 4096),
        _ => null,
      },
      _height = switch (input['height']) {
        final num height when height.isFinite => height.toInt().clamp(1, 512),
        _ => null,
      };

  final bool labelVisible;
  final String initial;
  final int most;
  final int? lines, _height;

  /// Null for a field of one line.
  int? get height => _height == null && lines == null
      ? null
      : _height ?? math.min(9 * (lines ?? 4) + 8, 512);

  bool fits(String text) =>
      text.length <= most &&
      (height != null || !text.contains('\n')) &&
      (lines == null || '\n'.allMatches(text).length < lines!);
}

final class DialogCheck extends DialogInput {
  DialogCheck._(super.input) : initial = input['initial'] == true;

  final bool initial;
}

final class DialogChoice extends DialogInput {
  DialogChoice._(super.input)
    : labelVisible = input['labelVisible'] != false,
      options = <({String id, String label})>[
        for (final Map<String, Object?> option in DialogForm._maps(
          input['options'],
        ))
          (
            id: _text(option['id']) ?? '',
            label: _text(option['label']) ?? _text(option['id']) ?? '',
          ),
      ],
      _initial = input['initial'];

  final bool labelVisible;
  final List<({String id, String label})> options;
  final Object? _initial;

  int get first => math.max(
    0,
    options.indexWhere(
      (({String id, String label}) option) => option.id == _initial,
    ),
  );
}

/// `NumberRangeInput`. The client counts it in floats.
final class DialogNumber extends DialogInput {
  DialogNumber._(super.input)
    : start = _float(input['start']) ?? 0,
      end = _float(input['end']) ?? 1,
      step = _float(input['step']),
      format = _text(input['labelFormat']),
      _initial = _float(input['initial']);

  final double start, end;
  final double? step, _initial;
  final String? format;

  static double? _float(Object? value) =>
      value is num && value.isFinite ? javaFloat(value.toDouble()) : null;

  double get _begin => _initial ?? javaFloat((start + end) / 2);

  double _share(double value) =>
      start == end ? .5 : javaFloat((value - start) / (end - start));

  /// Where the handle stands at first, 0 to 1.
  double get first => _share(_begin);

  /// The number that a handle at [share] sends: `computeScaledValue`.
  double at(double share) {
    final double value = javaFloat(start + share * (end - start));
    final double? step = this.step;
    if (step == null || step <= 0) return value;
    final int steps = javaRound((value - _begin) / step);
    final double result = javaFloat(_begin + steps * step);
    final double there = _share(result);
    return there >= 0 && there <= 1
        ? result
        : javaFloat(_begin + (steps - steps.sign) * step);
  }

  String textAt(double share) {
    final double value = at(share);
    if (value == value.truncateToDouble()) return '${value.toInt()}';
    // `Float.toString`: as few digits as tell it from its neighbours.
    for (int digits = 1; digits < 9; digits++) {
      final double short = double.parse(value.toStringAsPrecision(digits));
      if (javaFloat(short) == value) return '$short';
    }
    return '$value';
  }

  static final RegExp _place = RegExp(r'%(?:(\d+)\$)?([s%])');

  /// The label with [name] for its own name, which is [label] with its
  /// colours.
  String labelAt(double share, {String? name}) {
    final List<String> values = <String>[name ?? label, textAt(share)];
    int next = 0;
    return (format ?? '%s: %s').replaceAllMapped(_place, (Match place) {
      if (place[2] == '%') return '%';
      final int at = switch (place[1]) {
        final String number => int.parse(number) - 1,
        null => next++,
      };
      return at >= 0 && at < values.length ? values[at] : '';
    });
  }
}
