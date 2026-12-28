import 'package:arcane_ui/arcane_ui.dart';

import '../config/defaults.dart';
import '../l10n/hui_localizations.dart';
import '../logic/gloss_text.dart' show glossTextRequiresFastRefresh;
import '../logic/hui_geometry.dart' show huiCharCell;
import '../logic/number_value.dart';
import '../model/hui_icons.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/plain_rows.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../services/image_library.dart';
import 'box_rows.dart';
import 'catalog.dart';
import 'display_rows.dart';
import 'fold_row.dart';
import 'frames_row.dart';
import 'image_row.dart';
import 'inner_rows.dart';
import 'kept_values.dart';
import 'lines_row.dart';
import 'name_field.dart';
import 'name_source.dart';
import 'pick_row.dart';
import 'refresh_rows.dart';
import 'type_select.dart';

enum IconKind {
  text('text', Words('Text')),
  image('textImage', Words('Image')),
  animated('animatedTextImage', Words('Animated')),
  item('item', Words('Item')),
  block('block', Words('Block')),
  customItem('customItem', Words('Custom item')),
  entity('entity', Words('Entity')),
  playerHead('playerHead', Words('Player head'));

  const IconKind(this.type, this.label);

  /// Its name in the file.
  final String type;
  final Words label;

  static IconKind? of(Object? icon) => switch (icon) {
    {'type': final String type} =>
      IconKind.values.where((IconKind kind) => kind.type == type).firstOrNull,
    _ => null,
  };
}

/// An icon: its type, the settings of the type, then display and box.
final class IconRows extends RowSpec {
  const IconRows(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen,
    super.onWrite,
    this.kinds = const <IconKind>{...IconKind.values},
    this.optional = true,
    this.typeLabel = const Words('Type'),
  });

  final Set<IconKind> kinds;

  /// The name of the choice between the [kinds], where another Type stands
  /// above it.
  final Words typeLabel;

  /// Whether there may be no icon.
  final bool optional;

  List<RowSpec> _rows(PropertyContext icon) => <RowSpec>[
    _IconTypeRow(this),
    ...?_rowsOf[IconKind.of(icon.value(JsonPath.document))],
  ];

  @override
  Iterable<(PropertyContext, RowSpec)> inside(PropertyContext context) =>
      <(PropertyContext, RowSpec)>[
        for (final RowSpec row in _rows(context.below(path)))
          (context.below(path), row),
      ];

  @override
  Widget build(PropertyContext context) {
    final PropertyContext icon = context.below(path);
    final List<RowSpec> rows = _rows(icon);
    return WholeRow(
      context,
      this,
      InnerRows(icon, <RowSpec>[
        ...rows,
        ...otherKeys(icon, <String>{
          'type',
          for (final RowSpec row in rows)
            if (!row.path.isDocument) row.path.text,
        }),
      ], owner: this),
    );
  }

  static final RowSpec _style = FoldRow(
    const DisplayRows(
      JsonPath('style'),
      Words('Display style'),
      missing: <String, Object?>{},
    ),
  );
  static final RowSpec _objectStyle = FoldRow(
    const DisplayRows(
      JsonPath('style'),
      Words('Display style'),
      hasText: false,
      missing: <String, Object?>{},
    ),
  );
  static const RowSpec _name = TextRow(
    JsonPath('name'),
    Words('Name'),
    preview: true,
  );
  static const RowSpec _lore = LinesRow(JsonPath('lore'), Words('Lore'));
  static const RowSpec _count = NumberRow(
    JsonPath('count'),
    Words('Count'),
    rule: NumberRule(min: 1, max: 99, whole: true),
  );
  static const RowSpec _countFormat = TextRow(
    JsonPath('countFormat'),
    Words('Count format'),
    preview: true,
  );
  static const NumberRule _plane = NumberRule(min: .01, max: 64, step: .05);

  static final Map<IconKind, List<RowSpec>> _rowsOf = <IconKind, List<RowSpec>>{
    IconKind.text: <RowSpec>[
      const TextAreaRow(JsonPath('text'), Words('Text'), preview: true),
      const IntervalRow(
        JsonPath('refreshTicks'),
        Words('Dynamic text refresh'),
        start: huiRuntimeDefaultTextRefreshTicks,
        rule: NumberRule(min: 0, max: 1200, whole: true),
        usual: _usualRefresh,
      ),
      FoldRow(const BoxRows(JsonPath('box'), Words('Box decoration'))),
      _style,
    ],
    IconKind.image: <RowSpec>[
      const ImageRow(JsonPath('path'), Words('Image')),
      const _ImageSizeRow(),
      _style,
    ],
    IconKind.animated: <RowSpec>[
      const FramesRow(JsonPath('source'), Words('Frames')),
      const TimeRow(
        JsonPath('speed'),
        Words('Speed'),
        rule: NumberRule(min: 2, max: 1200, whole: true),
      ),
      _style,
    ],
    IconKind.item: <RowSpec>[
      const PickRow(
        JsonPath('item'),
        Words('Material'),
        catalog: Catalog.items,
        free: true,
      ),
      _count,
      const NumberRow(
        JsonPath('customModelValue'),
        Words('Model value'),
        rule: NumberRule(min: 0, whole: true),
      ),
      _name,
      _lore,
      _countFormat,
      _objectStyle,
    ],
    IconKind.block: <RowSpec>[
      const PickRow(
        JsonPath('block'),
        Words('Block'),
        catalog: Catalog.blocks,
        free: true,
      ),
      _name,
      _lore,
      _objectStyle,
    ],
    IconKind.customItem: <RowSpec>[
      const _ProviderRow(),
      const _CustomItemRow(),
      _count,
      _name,
      _lore,
      _countFormat,
      _objectStyle,
    ],
    IconKind.entity: const <RowSpec>[
      PickRow(
        JsonPath('entity'),
        Words('Entity type'),
        catalog: Catalog.entities,
        free: true,
      ),
      NumberRow(
        JsonPath('width'),
        Words('Click width'),
        rule: _plane,
        unit: Words('blocks'),
      ),
      NumberRow(
        JsonPath('height'),
        Words('Click height'),
        rule: _plane,
        unit: Words('blocks'),
      ),
    ],
    IconKind.playerHead: <RowSpec>[
      const PickRow(
        JsonPath('player'),
        Words('Player'),
        catalog: Catalog.players,
        free: true,
        placeholder: huiDefaultPlayerHeadSource,
      ),
      const TimeRow(
        JsonPath('refreshTicks'),
        Words('Refresh'),
        rule: NumberRule(min: 0, max: 1200, whole: true),
      ),
      _name,
      _lore,
      _objectStyle,
    ],
  };

  static int _usualRefresh(PropertyContext icon) =>
      glossTextRequiresFastRefresh(icon.text(const JsonPath('text')))
      ? 1
      : huiRuntimeDefaultTextRefreshTicks;
}

/// What sort of icon it is. Its old settings come back with the old type.
final class _IconTypeRow extends RowSpec {
  _IconTypeRow(this.icon) : super(JsonPath.document, icon.typeLabel);

  final IconRows icon;

  static const String _none = '';

  @override
  List<JsonPath> get paths => icon.optional ? super.paths : const <JsonPath>[];

  @override
  Widget build(PropertyContext context) {
    final Object? value = context.value(path);
    final IconKind? kind = IconKind.of(value);
    final String? type = switch (value) {
      {'type': final String type} => type,
      _ => null,
    };
    return PropertyRow(
      context,
      this,
      note: value == null ? huiText('Gloss draws a magenta checker') : null,
      (RowEdit edit) => TypeSelect<String>(
        id: edit.id,
        label: edit.label,
        value: value == null
            ? _none
            : (icon.kinds.contains(kind) ? kind!.type : null),
        unknown: type ?? huiText('Icon'),
        locked: edit.locked,
        options: <(String, Words)>[
          if (icon.optional) (_none, const Words('No icon')),
          for (final IconKind kind in IconKind.values)
            if (icon.kinds.contains(kind)) (kind.type, kind.label),
        ],
        onChosen: (String next) {
          if (type != null) KeptValues.keep(context, type, value);
          edit.refuse(
            next == _none
                ? edit.clear()
                : edit.write(
                    KeptValues.of(context, next) ?? _fresh(next, value),
                  ),
          );
        },
      ),
    );
  }

  /// A new icon with what the old one had and the new type takes as well.
  static Map<String, Object?> _fresh(String type, Object? old) {
    final Map<String, Object?> icon = createDefaultIcon(type).toJson();
    if (old is! Map<String, Object?>) return icon;
    if (type == 'animatedTextImage') {
      if (old['path'] case final String path when path.isNotEmpty) {
        icon['source'] = <Object?>[path];
      }
    }
    if (type == 'textImage') {
      if (old['source'] case [final String first, ...]) icon['path'] = first;
    }
    if (type != 'entity' && old['style'] != null) icon['style'] = old['style'];
    return icon;
  }
}

/// How large a picture is in its file and in the game.
final class _ImageSizeRow extends RowSpec {
  const _ImageSizeRow()
    : super(
        const JsonPath('path'),
        const Words('In-game size'),
        shownWhen: _isStored,
      );

  static StoredImage? _image(PropertyContext icon) =>
      icon.workspace.images.byPath(icon.text(const JsonPath('path')));

  static bool _isStored(PropertyContext icon) => _image(icon) != null;

  static String _blocks(int pixels) =>
      formatNumber(pixels * huiCharCell, decimals: 2);

  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  Widget build(PropertyContext context) {
    final StoredImage image = _image(context)!;
    return PropertyRow(
      context,
      this,
      (RowEdit edit) => StyledBox.text(
        huiText(
          '{width} x {height} blocks, {columns} characters in {lines} lines',
          <String, Object?>{
            'width': _blocks(image.width),
            'height': _blocks(image.height),
            'columns': image.width,
            'lines': image.height,
          },
        ),
      ),
      hasControlId: false,
    );
  }
}

/// The plugin that a custom item comes from.
final class _ProviderRow extends RowSpec {
  const _ProviderRow()
    : super(const JsonPath('provider'), const Words('Provider'));

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final String value = context.text(path, huiAutoItemProvider);
        final List<FoundName> known = NameSource(
          context.session,
          context.workspace,
          Catalog.providers,
        ).find('');
        return ArcaneSelect(
          id: edit.id,
          ariaLabel: edit.label,
          disabled: edit.locked,
          value: value,
          options: <ArcaneSelectOption>[
            for (final FoundName provider in known)
              ArcaneSelectOption(
                label: provider.note ?? provider.value,
                value: provider.value,
              ),
            if (!known.any((FoundName provider) => provider.value == value))
              ArcaneSelectOption(
                label: huiText('{provider} (unknown)', <String, Object?>{
                  'provider': value,
                }),
                value: value,
              ),
          ],
          onChanged: (String next) => edit.refuse(edit.write(next)),
        );
      });
}

/// The id of a custom item. Every plugin writes them in its own way, so the
/// row says how.
final class _CustomItemRow extends RowSpec {
  const _CustomItemRow()
    : super(const JsonPath('item'), const Words('Item id'));

  @override
  Widget build(PropertyContext context) {
    final String provider = context.text(
      const JsonPath('provider'),
      huiAutoItemProvider,
    );
    final HuiItemProviderInfo? info = huiItemProviderInfo[provider];
    return PropertyRow(
      context,
      this,
      note: info == null
          ? null
          : huiText('{format}. Example: {example}', <String, Object?>{
              'format': huiText(info.idFormat),
              'example': info.example,
            }),
      (RowEdit edit) => NameField(
        source: NameSource(
          context.session,
          context.workspace,
          Catalog.customItems,
          provider: provider,
        ),
        id: edit.id,
        label: edit.label,
        value: context.text(path),
        placeholder: info?.example,
        free: true,
        locked: edit.locked,
        onRefused: edit.refuse,
        onName: (String name) => name.isEmpty ? edit.clear() : edit.write(name),
      ),
    );
  }
}
