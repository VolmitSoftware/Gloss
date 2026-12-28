import 'package:arcane_ui/arcane_ui.dart';

import '../doctype/doctype.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../model/hui_icons.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../state/workspace.dart' show WorkspaceDocKind;
import 'color_field.dart';
import 'color_row.dart';
import 'inner_rows.dart';
import 'number_line.dart';
import 'shaped_context.dart';

/// How a display entity stands in the world: billboard, scale, glow, light
/// and the rest.
final class DisplayRows extends RowSpec {
  const DisplayRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.hasText = true,
    this.missing,
  });

  /// Whether the game draws it as text. Items and blocks ignore the settings
  /// of a text.
  final bool hasText;

  /// What counts while the file has no style. Null takes what the kind of the
  /// document starts with.
  final Map<String, Object?>? missing;

  @override
  Object? fresh(PropertyContext context) => _missing(context);

  Map<String, Object?> _missing(PropertyContext context) =>
      missing ??
      _ofKinds.putIfAbsent(
        context.kind,
        () => _own(DocumentTypeRegistry.of(context.kind).displayStyle),
      );

  static final Map<String, Object?> _plain = HuiIconStyle().toJson();
  static final Map<WorkspaceDocKind, Map<String, Object?>> _ofKinds =
      <WorkspaceDocKind, Map<String, Object?>>{};

  /// What of [style] is not what a style without it has.
  static Map<String, Object?> _own(HuiIconStyle style) => <String, Object?>{
    for (final MapEntry<String, Object?> entry in style.toJson().entries)
      if (!sameJson(entry.value, _plain[entry.key])) entry.key: entry.value,
  };

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row in _rows) (context.below(path), row),
      ];

  @override
  Widget build(PropertyContext context) {
    final PropertyContext style = ShapedContext(
      context.below(path),
      MissingShape(_missing(context)),
    );
    final List<RowSpec> rows = <RowSpec>[
      for (final RowSpec row in _rows)
        if (hasText || !_textKeys.contains(row) || style.isWritten(row.path))
          row,
      ...otherKeys(style, _known),
    ];
    return WholeRow(
      context,
      this,
      Collection(
        children: <Widget>[
          InnerRows(style, rows, owner: this),
          if (!context.locked && context.isWritten(path))
            _UseDefaults(context: context, path: path),
        ],
      ),
    );
  }

  static const JsonPath _scale = JsonPath('scaleX');
  static const JsonPath _light = JsonPath('blockLight');

  static const List<RowSpec> _textKeys = <RowSpec>[
    SwitchRow(JsonPath('shadow'), Words('Text shadow')),
    SwitchRow(JsonPath('seeThrough'), Words('See through blocks')),
    ChoiceRow(
      JsonPath('textAlignment'),
      Words('Alignment'),
      options: <Choice>[
        ('left', Words('Left')),
        ('center', Words('Center')),
        ('right', Words('Right')),
      ],
    ),
    ColorRow(JsonPath('backgroundArgb'), Words('Background'), alpha: true),
    NumberRow(
      JsonPath('textOpacity'),
      Words('Opacity'),
      rule: NumberRule(min: 0, max: 255, whole: true),
    ),
    NumberRow(
      JsonPath('lineWidth'),
      Words('Line width'),
      rule: NumberRule(min: 1, max: 16384, whole: true),
      advanced: true,
    ),
  ];

  static const List<RowSpec> _rows = <RowSpec>[
    ChoiceRow(
      JsonPath('billboard'),
      Words('Billboard'),
      options: <Choice>[
        ('fixed', Words('Fixed')),
        ('vertical', Words('Vertical')),
        ('horizontal', Words('Horizontal')),
        ('center', Words('Facing the viewer')),
      ],
    ),
    _ScaleRow(),
    _GlowRow(),
    ..._textKeys,
    _LightRow(),
    NumberRow(
      JsonPath('viewRange'),
      Words('Display view range'),
      rule: NumberRule(min: .01, max: 64, step: .05),
      advanced: true,
    ),
    NumberRow(
      JsonPath('shadowRadius'),
      Words('Shadow radius'),
      rule: NumberRule(min: 0, max: 64, step: .05),
      advanced: true,
    ),
    NumberRow(
      JsonPath('shadowStrength'),
      Words('Shadow strength'),
      rule: NumberRule(min: 0, max: 1, step: .05),
      advanced: true,
    ),
    NumberRow(
      JsonPath('cullingWidth'),
      Words('Cull width'),
      rule: NumberRule(min: 0, max: 4096, step: .05),
      advanced: true,
    ),
    NumberRow(
      JsonPath('cullingHeight'),
      Words('Cull height'),
      rule: NumberRule(min: 0, max: 4096, step: .05),
      advanced: true,
    ),
  ];

  static final Set<String> _known = <String>{
    for (final RowSpec row in _rows)
      for (final JsonPath path in row.paths) path.text,
  };
}

/// Takes the whole style out of the file.
class _UseDefaults extends StatelessWidget {
  const _UseDefaults({required this.context, required this.path});

  final PropertyContext context;
  final JsonPath path;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[
      BoxStyle(
        display: BoxDisplay.flex,
        padding: Insets.symmetric(horizontal: Length.px(6)),
      ),
    ],
    children: <Widget>[
      Button.ghost(
        label: huiText('Use defaults'),
        icon: ArcaneIcon.rotateCcw(size: IconSize.sm),
        size: ButtonSize.sm,
        onPressed: () {
          final PropertyContext part = this.context;
          final String? problem = part.document.clear(
            part.root.join(path),
            step: 'delete display style',
          );
          if (problem != null) part.session.messages.problem(problem);
        },
      ),
    ],
  );
}

final class _ScaleRow extends NumbersRow {
  const _ScaleRow() : super(DisplayRows._scale, const Words('Scale'));

  @override
  List<(JsonPath, String)> get parts => const <(JsonPath, String)>[
    (JsonPath('scaleX'), 'X'),
    (JsonPath('scaleY'), 'Y'),
    (JsonPath('scaleZ'), 'Z'),
  ];

  @override
  NumberRule get rule =>
      const NumberRule(min: .01, max: 64, step: .05, decimals: 2);
}

const BoxStyle _switchLine = BoxStyle(
  display: BoxDisplay.flex,
  align: BoxAlign.center,
  wrap: true,
  columnGap: Length.px(10),
  rowGap: Length.px(4),
  minWidth: Length.zero,
);

final class _GlowRow extends RowSpec {
  const _GlowRow()
    : super(const JsonPath('glowColor'), const Words('Glow outline'));

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final Object? color = context.value(path);
    return StyledBox(
      styles: const <BoxStyle>[_switchLine],
      children: <Widget>[
        ToggleSwitch(
          states: KitWords.onOff,
          id: edit.id,
          value: color != null,
          label: '',
          ariaLabel: edit.label,
          onChanged: edit.locked
              ? null
              : (bool on) =>
                    edit.refuse(on ? edit.write('#FFFFFFFF') : edit.clear()),
        ),
        if (color != null)
          ColorField(
            store: context.workspace.store,
            label: huiText('Glow color'),
            value: '$color',
            alpha: true,
            locked: edit.locked,
            onRefused: edit.refuse,
            onWrite: (String? next) =>
                next == null ? edit.clear() : edit.write(next),
          ),
      ],
    );
  });
}

/// The light on the display. Without a value the world lights it.
final class _LightRow extends RowSpec {
  const _LightRow()
    : super(
        DisplayRows._light,
        const Words('Override brightness'),
        advanced: true,
      );

  static const JsonPath _sky = JsonPath('skyLight');

  @override
  List<JsonPath> get paths => const <JsonPath>[DisplayRows._light, _sky];

  /// The server refuses one without the other.
  static String? _set(PropertyContext context, bool on) {
    const String step = 'brightness override';
    if (on) {
      return context.document.writeAll(<JsonPath, Object?>{
        context.root.join(DisplayRows._light): 15,
        context.root.join(_sky): 15,
      }, step: step);
    }
    final Object? style = context.value(JsonPath.document);
    if (style is! Map<String, Object?>) return huiText('Cannot be read');
    return context.document.write(context.root, <String, Object?>{
      for (final MapEntry<String, Object?> entry in style.entries)
        if (entry.key != 'blockLight' && entry.key != 'skyLight')
          entry.key: entry.value,
    }, step: step);
  }

  @override
  Widget build(PropertyContext context) => PropertyRow(context, this, (
    RowEdit edit,
  ) {
    final bool on = paths.any((JsonPath path) => context.value(path) != null);
    return StyledBox(
      styles: const <BoxStyle>[_switchLine],
      children: <Widget>[
        ToggleSwitch(
          states: KitWords.onOff,
          value: on,
          label: '',
          ariaLabel: edit.label,
          onChanged: edit.locked
              ? null
              : (bool on) => edit.refuse(_set(context, on)),
        ),
        if (on)
          NumberLine(edit, <(JsonPath, String)>[
            (DisplayRows._light, huiText('Block light')),
            (_sky, huiText('Sky light')),
          ], rule: const NumberRule(min: 0, max: 15, whole: true)),
      ],
    );
  }, hasControlId: false);
}
