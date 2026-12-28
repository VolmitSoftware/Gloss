import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../logic/color_value.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/number_rows.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../stage/written_color.dart';
import '../../value/color_field.dart';

/// An animation has a glow as one whole number, `0xAARRGGBB`, and 0 for none.
Color? glowColor(Object? value) => switch (value) {
  final num number when number > 0 && number <= 0xffffffff => colorOfNumber(
    number.round(),
  ),
  _ => null,
};

String glowText(Object? value) => switch (glowColor(value)) {
  final Color color => ColorField.write(color, alpha: true),
  null => huiText('None'),
};

int _numberOf(String? color) => switch (huiParseHexColor(color)) {
  HuiColorParts(:final int a, :final int r, :final int g, :final int b) =>
    a * 0x1000000 + (r << 16 | g << 8 | b),
  null => 0,
};

ColorField _glowField(
  PropertyContext part,
  JsonPath path,
  RowEdit edit, {
  required String id,
  required String label,
}) => ColorField(
  store: part.workspace.store,
  id: id,
  label: label,
  alpha: true,
  value: switch (glowColor(part.value(path))) {
    final Color color => ColorField.write(color, alpha: true),
    null => null,
  },
  placeholder: huiText('None'),
  locked: edit.locked,
  onRefused: edit.refuse,
  onWrite: (String? color) => edit.write(_numberOf(color), at: path),
);

/// The glow of a keyframe.
final class GlowRow extends RowSpec {
  const GlowRow(super.path, super.label);

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    (RowEdit edit) =>
        _glowField(context, path, edit, id: edit.id, label: edit.label),
  );
}

/// The glow and the light that one material has in a property map.
final class MaterialPropertiesRow extends RowSpec {
  const MaterialPropertiesRow(super.path, super.label);

  static const JsonPath _glow = JsonPath('glow');
  static const JsonPath _light = JsonPath('lightLevel');

  static const List<BoxStyle> _line = <BoxStyle>[
    BoxStyle(
      display: BoxDisplay.flex,
      align: BoxAlign.center,
      wrap: true,
      rowGap: Length.px(4),
      columnGap: Length.px(8),
      minWidth: Length.zero,
    ),
  ];

  @override
  Widget build(PropertyContext context) => PropertyRow(
    context,
    this,
    hasControlId: false,
    (RowEdit edit) => StyledBox(
      styles: _line,
      children: <Widget>[
        _glowField(
          context,
          path.join(_glow),
          edit,
          id: '${edit.id}-glow',
          label: '${edit.label} ${huiText('Glow color')}',
        ),
        NumberField(
          id: '${edit.id}-light',
          label: '${edit.label} ${huiText('Light')}',
          value: switch (context.value(path.join(_light))) {
            final num light => light.toDouble(),
            _ => null,
          },
          fallback: 0,
          rule: const NumberRule(min: 0, max: 15, decimals: 2),
          unit: huiText('Light'),
          width: 110,
          locked: edit.locked,
          onRefused: edit.refuse,
          onWrite: (double? light) => edit.write(
            const NumberRule(decimals: 2).stored(light ?? 0),
            at: path.join(_light),
          ),
        ),
      ],
    ),
  );
}

/// The property map that a keyframe takes its value from, out of the ones of
/// the same animation.
final class PropertyMapRow extends RowSpec {
  const PropertyMapRow(super.path, super.label);

  static const String _none = '-';

  /// The animation that [keyframe] belongs to: over it stand its list, its
  /// track, its clip, its profile, and the lists of those.
  static JsonPath animationOf(JsonPath keyframe) {
    JsonPath at = keyframe;
    for (int step = 0; step < 8; step++) {
      at = at.parent!;
    }
    return at;
  }

  static List<String> _maps(PropertyContext context) =>
      switch (context.document.read(
        animationOf(context.root).join(const JsonPath('materialProperties')),
      )) {
        final Map<String, Object?> maps => maps.keys.toList(),
        _ => const <String>[],
      };

  @override
  Object? watch(PropertyContext context) =>
      '${context.value(path)}|${_maps(context).join('|')}';

  @override
  Widget build(PropertyContext context) {
    final String chosen = context.text(path).trim();
    final List<String> maps = _maps(context);
    return PropertyRow(
      context,
      this,
      (RowEdit edit) => ArcaneSelect(
        id: edit.id,
        ariaLabel: edit.label,
        disabled: edit.locked,
        value: chosen.isEmpty ? _none : '=$chosen',
        options: <ArcaneSelectOption>[
          ArcaneSelectOption(label: huiText('None'), value: _none),
          for (final String name in maps)
            ArcaneSelectOption(label: name, value: '=$name'),
          if (chosen.isNotEmpty && !maps.contains(chosen))
            ArcaneSelectOption(
              label: huiText('{current} (unknown)', <String, Object?>{
                'current': chosen,
              }),
              value: '=$chosen',
            ),
        ],
        onChanged: (String name) => edit.refuse(
          name == _none ? edit.clear() : edit.write(name.substring(1)),
        ),
      ),
    );
  }
}
