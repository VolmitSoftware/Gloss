import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/duration_value.dart';
import '../../logic/number_value.dart';
import '../property_context.dart';
import '../specs.dart';
import 'property_row.dart';

/// What a number may be, and how the file has it.
final class NumberRule {
  const NumberRule({
    this.min,
    this.max,
    this.decimals = 3,
    this.whole = false,
    this.step = 1,
    this.optional = false,
  });

  final double? min, max;
  final int decimals;
  final bool whole;

  /// The ends of what the server reads: its whole numbers have 32 bits, and no
  /// world goes further than the other ones.
  double get least => min ?? (whole ? -2147483647 : -30000000);
  double get most => max ?? (whole ? 2147483647 : 30000000);

  /// One press of an arrow key.
  final double step;

  /// Whether an empty field takes the value out of the file.
  final bool optional;

  String write(double value) =>
      formatNumber(value, decimals: decimals, integer: whole);

  num stored(double value) => whole || value == value.roundToDouble()
      ? value.round()
      : normalizeNumber(value, decimals: decimals);
}

/// A [WorkNumber] for a [NumberRule], in the language of the page. Anything
/// can use it, not only a row.
class NumberField extends StatefulWidget {
  const NumberField({
    required this.value,
    required this.onWrite,
    required this.label,
    this.rule = const NumberRule(),
    this.fallback,
    this.id,
    this.letter,
    this.unit,
    this.locked = false,
    this.onRefused,
    this.width = 150,
    super.key,
  });

  /// Null while nothing is set.
  final double? value;

  /// Null for an empty field, where [NumberRule.optional] allows it. The
  /// answer is why the number was not written, or null.
  final String? Function(double? value) onWrite;

  /// Hears what is wrong with the field, and null once it is a value again.
  final ValueChanged<String?>? onRefused;
  final NumberRule rule;

  /// The default, shown while nothing is set.
  final double? fallback;
  final String label;
  final String? id, letter, unit;
  final bool locked;
  final double width;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  /// What was typed, while the file has it with fewer digits. The field takes
  /// the shorter one when it is left, not under the hands.
  double? _typed;

  double? get _shown {
    final NumberRule rule = widget.rule;
    final double? value = widget.value == null
        ? null
        : rule.stored(widget.value!).toDouble();
    final double? typed = _typed;
    return typed != null && rule.stored(typed) == value ? typed : value;
  }

  void _leave(bool within) {
    if (!within && _typed != null) setState(() => _typed = null);
  }

  void _change(double? next) {
    _typed = next;
    final String? refused = widget.onWrite(next);
    if (refused != null) widget.onRefused?.call(refused);
  }

  @override
  Widget build(BuildContext context) {
    final NumberRule rule = widget.rule;
    return StyledBox(
      onFocus: _leave,
      styles: <BoxStyle>[
        const BoxStyle(
          display: BoxDisplay.flex,
          width: Length.full,
          minWidth: Length.zero,
        ),
        BoxStyle(maxWidth: Length.px(widget.width)),
      ],
      children: <Widget>[
        WorkNumber(
          id: widget.id,
          label: widget.label,
          value: _shown,
          placeholder: widget.fallback == null
              ? null
              : rule.write(widget.fallback!),
          min: rule.least,
          max: rule.most,
          step: rule.step,
          whole: rule.whole,
          // An empty field where a default counts goes back to the value.
          required: !rule.optional && widget.value != null,
          letter: widget.letter,
          unit: widget.unit,
          readOnly: widget.locked,
          width: widget.width,
          words: _words,
          onProblem: widget.onRefused,
          onChanged: _change,
        ),
      ],
    );
  }

  static String _words(WorkNumberFault fault, String? min, String? max) =>
      switch (fault) {
        WorkNumberFault.empty ||
        WorkNumberFault.unreadable => huiText('Enter a number'),
        WorkNumberFault.fraction => huiText('Enter a whole number'),
        WorkNumberFault.range =>
          max == null
              ? huiText('At least {min}', <String, Object?>{'min': min})
              : huiText('At most {max}', <String, Object?>{'max': max}),
      };
}

double? _numberOf(Object? value) => switch (value) {
  final num number => number.toDouble(),
  final String text => parseNumber(text),
  _ => null,
};

/// A number with its limits.
final class NumberRow extends RowSpec {
  const NumberRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.rule = const NumberRule(),
    this.unit,
    this.unlimited = false,
    this.unlimitedStart = 100,
    this.fallback,
    this.standard,
  });

  final NumberRule rule;
  final Words? unit;

  /// A missing value means no limit: a checkbox stands before the field.
  final bool unlimited;

  /// What the field starts with when the checkbox is turned off.
  final double unlimitedStart;

  /// What counts when neither the file nor the JSON model says it.
  final double? fallback;

  @override
  final double? standard;

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final double? value = _numberOf(context.value(path));
    final Widget field = NumberField(
      id: edit.id,
      label: edit.label,
      value: value,
      fallback: _numberOf(context.defaultAt(path)) ?? fallback,
      rule: rule,
      unit: unit?.text,
      locked: edit.locked,
      onRefused: edit.refuse,
      onWrite: (double? next) =>
          next == null ? edit.clear() : edit.write(rule.stored(next)),
    );
    if (!unlimited) return field;
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        Checkbox(
          // The name of the row leads to the checkbox while there is no field.
          id: value == null ? edit.id : null,
          value: value == null,
          label: huiText('Unlimited'),
          onChanged: edit.locked
              ? null
              : (bool on) => edit.refuse(
                  on ? edit.clear() : edit.write(rule.stored(unlimitedStart)),
                ),
        ),
        if (value != null) field,
      ],
    );
  });
}

const BoxStyle _line = BoxStyle(
  display: BoxDisplay.flex,
  align: BoxAlign.center,
  wrap: true,
  columnGap: Length.px(10),
  rowGap: Length.px(4),
  minWidth: Length.zero,
);

/// A number on a track. The field may go past the ends of the track.
final class SliderRow extends RowSpec {
  const SliderRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    required this.min,
    required this.max,
    this.step = .01,
    this.rule = const NumberRule(),
    this.unit,
  });

  /// The ends of the track.
  final double min, max;
  final double step;
  final NumberRule rule;
  final Words? unit;

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final double? value = _numberOf(context.value(path));
    final double shown = value ?? _numberOf(context.defaultAt(path)) ?? min;
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          align: BoxAlign.center,
          columnGap: Length.px(10),
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(grow: 1, basis: Length.zero, minWidth: Length.px(60)),
          ],
          children: <Widget>[
            ArcaneSlider(
              value: shown.clamp(min, max).toDouble(),
              min: min,
              max: max,
              step: step,
              ariaLabel: edit.label,
              ariaValueText: rule.write(shown),
              showBounds: false,
              showValue: false,
              disabled: edit.locked,
              onChanged: (double next) => edit.refuse(
                edit.write(
                  rule.stored(
                    snapToStep(next, step: step, decimals: rule.decimals),
                  ),
                ),
              ),
            ),
          ],
        ),
        StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(display: BoxDisplay.flex, width: Length.px(84), shrink: 0),
          ],
          children: <Widget>[
            NumberField(
              id: edit.id,
              label: edit.label,
              value: value,
              fallback: shown,
              rule: rule,
              unit: unit?.text,
              locked: edit.locked,
              onRefused: edit.refuse,
              onWrite: (double? next) =>
                  next == null ? edit.clear() : edit.write(rule.stored(next)),
            ),
          ],
        ),
      ],
    );
  });
}

/// A time in the unit of the file, read in seconds behind the field.
final class TimeRow extends RowSpec {
  const TimeRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.unit = HuiDurationUnit.ticks,
    this.rule = const NumberRule(min: 0, whole: true),
  });

  final HuiDurationUnit unit;
  final NumberRule rule;

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final double? value = _numberOf(context.value(path));
        final double? standard = _numberOf(context.defaultAt(path));
        return TimeField(
          value ?? standard,
          unit,
          field: NumberField(
            id: edit.id,
            label: edit.label,
            value: value,
            fallback: standard,
            rule: rule,
            unit: unit.suffix,
            locked: edit.locked,
            onRefused: edit.refuse,
            onWrite: (double? next) =>
                next == null ? edit.clear() : edit.write(rule.stored(next)),
          ),
        );
      });
}

/// A field for a time with its reading beside it. The field gives way, so that
/// the reading never goes under it.
class TimeField extends StatelessWidget {
  const TimeField(this.value, this.unit, {required this.field, super.key});

  final double? value;
  final HuiDurationUnit unit;
  final Widget field;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(10),
    width: Length.px(240),
    maxWidth: Length.full,
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_line],
    children: <Widget>[
      field,
      // Below a second, milliseconds would only be said twice.
      if (value case final double value
          when unit != HuiDurationUnit.milliseconds ||
              value == 0 ||
              value >= 1000)
        TimeReading(value, unit),
    ],
  );
}

/// `1 s` for a time in ticks.
class TimeReading extends StatelessWidget {
  const TimeReading(this.value, this.unit, {super.key});

  final double value;
  final HuiDurationUnit unit;

  @override
  Widget build(BuildContext context) => StyledBox.text(
    value == 0 ? huiText('at once') : huiFormatDuration(value, unit),
    styles: <BoxStyle>[
      const BoxStyle(
        fontSize: Length.rem(.75),
        whiteSpace: WhiteSpace.nowrap,
        shrink: 0,
        tabularFigures: true,
      ),
      BoxStyle(color: WorkColors.of(context).muted),
    ],
  );
}

/// How every row writes the three directions of the world.
const List<String> axisLetters = <String>['X', 'Y', 'Z'];

/// Several numbers that belong together, such as a place.
final class VectorRow extends RowSpec {
  const VectorRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.rule = const NumberRule(step: .1),
    this.fallback = 0,
    this.standard,
  });

  final NumberRule rule;
  final double fallback;

  @override
  final List<num>? standard;

  static const List<String> _keys = <String>['x', 'y', 'z'];

  static double? _at(Object? value, int index) => switch (value) {
    final List<Object?> list when index < list.length => _numberOf(list[index]),
    final Map<String, Object?> map => _numberOf(map[_keys[index]]),
    _ => null,
  };

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final Object? value = context.value(path);
    final Object? standard = context.defaultAt(path);
    final bool named =
        value is Map<String, Object?> ||
        value == null && standard is Map<String, Object?>;
    double shown(int index) =>
        _at(value, index) ?? _at(standard, index) ?? fallback;
    String? write(int index, double next) {
      num part(int at) => rule.stored(at == index ? next : shown(at));
      return edit.write(
        named
            ? <String, Object?>{
                ...?value as Map<String, Object?>?,
                for (int at = 0; at < _keys.length; at++) _keys[at]: part(at),
              }
            : <Object?>[for (int at = 0; at < _keys.length; at++) part(at)],
      );
    }

    return NumberFields(
      label: edit.label,
      children: <Widget>[
        for (final (int index, String name) in axisLetters.indexed)
          NumberField(
            id: index == 0 ? edit.id : null,
            label: '${edit.label} $name',
            letter: name,
            value: _at(value, index),
            fallback: shown(index),
            rule: rule,
            locked: edit.locked,
            onRefused: edit.refuse,
            onWrite: (double? next) => write(index, next ?? fallback),
          ),
      ],
    );
  }, wide: NumberFields.wideIn(context));
}

/// Fields that belong together, beside each other. They wrap only where a
/// number would have no room at all.
class NumberFields extends StatelessWidget {
  const NumberFields({
    required this.label,
    required this.children,
    this.least = 56,
    super.key,
  });

  /// Room for a word in front of the number.
  static const double besideWord = 136;

  final String label;
  final List<Widget> children;

  /// The narrowest that a field may be.
  final double least;

  /// Whether the row gives them its whole width, as fingers need larger
  /// fields.
  static bool wideIn(PropertyContext context) =>
      context.session.ui.viewport <= WorkSize.narrow;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      _fields,
      BoxStyle(columns: <Track>[Track.fitting(Length.px(least))]),
    ],
    semantics: BoxSemantics(role: BoxRole.group, label: label),
    children: children,
  );

  static const BoxStyle _fields = BoxStyle(
    display: BoxDisplay.grid,
    columnGap: Length.px(6),
    rowGap: Length.px(4),
    grow: 1,
    minWidth: Length.zero,
    maxWidth: Length.px(480),
  );
}
