import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/preview_expr.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../session/watch.dart';
import '../../stage/written_color.dart';
import '../../state/notifier.dart';
import '../../value/color_field.dart';
import '../../value/expression_field.dart';
import '../../value/expression_reading.dart';
import '../../value/expression_words.dart';

/// A colour of a card: a constant out of the picker, or a calculation.
final class CardColorRow extends RowSpec {
  const CardColorRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
  });

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) => _CardColor(edit, context.value(path)),
  );
}

class _CardColor extends StatefulWidget {
  const _CardColor(this.edit, this.value);

  final RowEdit edit;
  final Object? value;

  @override
  State<_CardColor> createState() => _CardColorState();
}

class _CardColorState extends State<_CardColor> {
  /// Whether somebody wants to calculate what is a constant now.
  bool _calculates = false;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    minWidth: Length.zero,
    width: Length.full,
  );
  static const BoxStyle _swatch = BoxStyle(
    width: Length.px(20),
    height: Length.px(20),
    shrink: 0,
    corners: BoxCorners.all(Length.px(4)),
  );

  @override
  Widget build(BuildContext context) {
    final RowEdit edit = widget.edit;
    final PropertyContext part = edit.context;
    final String text = rawExpression(widget.value);
    final bool constant = text.isEmpty || colorOf(text) != null;
    final bool calculates = !constant || _calculates;
    final String? standard = switch (part.defaultAt(edit.spec.path)) {
      final String color when color.isNotEmpty => color,
      _ => null,
    };
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        if (calculates) ...<Widget>[
          _shown(part),
          Expanded(
            child: ExpressionField(
              context: part,
              id: edit.id,
              label: edit.label,
              value: text,
              placeholder: standard,
              locked: edit.locked,
              onRefused: edit.refuse,
              onText: (String typed) => typed.trim().isEmpty
                  ? edit.clear()
                  : edit.write(typed.trim()),
            ),
          ),
        ] else
          Expanded(
            child: ColorField(
              store: part.workspace.store,
              id: edit.id,
              label: edit.label,
              alpha: true,
              value: text.isEmpty ? null : text,
              placeholder: standard,
              locked: edit.locked,
              onRefused: edit.refuse,
              onWrite: (String? color) =>
                  color == null ? edit.clear() : edit.write(color),
            ),
          ),
        if (constant && !edit.locked)
          IconButton(
            icon: (calculates ? ArcaneIcon.palette : ArcaneIcon.squareFunction)(
              size: IconSize.sm,
            ),
            size: ButtonSize.iconSm,
            tooltip: calculates
                ? huiText('Pick a color')
                : huiText('Use an expression'),
            onPressed: () => setState(() => _calculates = !_calculates),
          ),
      ],
    );
  }

  /// The colour that the calculation has at this moment.
  Widget _shown(PropertyContext part) => Watch<Color?>(
    on: <Listenable>[part.workspace.store.previewSim],
    pick: () => _colorNow(part, widget.value),
    builder: (BuildContext context, Color? color) => StyledBox(
      styles: <BoxStyle>[
        _swatch,
        BoxStyle(
          background: color,
          border: BoxLines.all(BoxLine(1, WorkColors.of(context).border)),
        ),
      ],
    ),
  );

  static Color? _colorNow(PropertyContext part, Object? raw) {
    if (raw is! String) return null;
    if (colorOf(raw) case final Color color) return color;
    return switch (sampleValue(part, raw)) {
      final num number => colorOfNumber(previewNarrowArgb(number.toDouble())),
      final String text => colorOf(text),
      _ => null,
    };
  }
}
