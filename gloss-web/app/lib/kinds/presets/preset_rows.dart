import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../config/kind_groups.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/document_presets.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/rows/property_row.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import 'preset_document.dart';

const String collectionsId = 'collections', presetsId = 'presets';

/// The name of a collection: the documents that it is for.
String collectionName(String collection) => kindLabel(presetKinds[collection]!);

/// The presets of [collection] by their names.
List<String> presetNames(PropertyContext part, String collection) =>
    switch (part.document.read(const JsonPath('presets').key(collection))) {
      final Map<String, Object?> presets => presets.keys.toList(),
      _ => const <String>[],
    };

/// The preset whose values come first. One that takes its values from this one
/// is not offered, because that would lead in a circle.
final class ExtendsRow extends RowSpec {
  const ExtendsRow() : super(const JsonPath('extends'), const Words('Extends'));

  static List<String> _parents(PropertyContext preset) {
    final PresetPlace place = presetPlaceOf(preset.part);
    final Object? file = preset.document.read(JsonPath.document);
    if (file is! Map<String, Object?>) return const <String>[];
    return <String>[
      for (final String name in presetNames(preset, place.collection))
        if (name != place.name &&
            !DocumentPresets.parentsOf(
              file,
              place.collection,
              name,
            ).contains(place.name))
          name,
    ];
  }

  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    ..._parents(context),
  ];

  @override
  Widget build(PropertyContext context) =>
      PropertyRow(context, this, (RowEdit edit) {
        final String parent = context.text(path);
        final List<String> names = _parents(context);
        return ArcaneSelect(
          id: edit.id,
          ariaLabel: edit.label,
          disabled: edit.locked,
          value: parent,
          options: <ArcaneSelectOption>[
            ArcaneSelectOption(value: '', label: huiText('None')),
            for (final String name in names)
              ArcaneSelectOption(value: name, label: name),
            if (parent.isNotEmpty && !names.contains(parent))
              ArcaneSelectOption(
                value: parent,
                label: huiText('{value} (unknown)', <String, Object?>{
                  'value': parent,
                }),
              ),
          ],
          onChanged: (String name) =>
              edit.refuse(name.isEmpty ? edit.clear() : edit.write(name)),
        );
      });
}

/// The way from the file to what a collection has: its default values and its
/// presets.
final class CollectionRow extends RowSpec {
  CollectionRow(this.collection)
    : super(const JsonPath('presets').key(collection), null);

  final String collection;

  JsonPath get _defaults => const JsonPath('defaults').key(collection);

  /// It has nothing of its own to set.
  @override
  List<JsonPath> get paths => const <JsonPath>[];

  @override
  bool Function(PropertyContext context)? get shownWhen => _isUsed;
  bool _isUsed(PropertyContext file) =>
      file.isWritten(_defaults) || presetNames(file, collection).isNotEmpty;

  @override
  Object? watch(PropertyContext context) => <Object?>[
    context.isWritten(_defaults),
    ...presetNames(context, collection),
  ];

  @override
  Widget build(PropertyContext context) => WorkProperty(
    label: collectionName(collection),
    control: StyledBox(
      styles: const <BoxStyle>[_buttons],
      children: <Widget>[
        if (context.isWritten(_defaults))
          _open(
            context,
            huiText('Default values'),
            PartRef(collectionsId, collection),
          ),
        for (final String name in presetNames(context, collection))
          _open(
            context,
            name,
            PartRef(
              presetsId,
              name,
              within: PartRef(collectionsId, collection),
            ),
          ),
      ],
    ),
  );

  static Widget _open(PropertyContext context, String label, PartRef part) =>
      Button.outline(
        label: label,
        size: ButtonSize.sm,
        truncate: true,
        onPressed: () => context.session.editPart(part),
        key: ValueKey<PartRef>(part),
      );

  static const BoxStyle _buttons = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(6),
    rowGap: Length.px(6),
    minWidth: Length.zero,
  );
}
