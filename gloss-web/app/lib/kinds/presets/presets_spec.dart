import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, Widget;

import '../../config/kind_groups.dart';
import '../../doctype/document_type_registry.dart';
import '../../property/json_path.dart';
import '../../property/part_tree.dart' show nextName;
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'new_preset_dialog.dart';
import 'preset_document.dart';
import 'preset_pages.dart';
import 'preset_rows.dart';
import 'presets_stage.dart';

/// The values that documents take over: one line per collection with its
/// default values, and its presets under it.
final class PresetsSpec extends KindSpec {
  const PresetsSpec();

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.presets;

  @override
  Widget stage(PropertyContext context) => PresetsStage(context);

  @override
  PageSpec get page => _page;
  static final PageSpec _page = PageSpec(
    <GroupSpec>[
      GroupSpec(
        id: 'collections',
        label: const Words('Collections'),
        open: true,
        rows: <RowSpec>[
          for (final String collection in _collections)
            CollectionRow(collection),
        ],
      ),
    ],
    known: const <JsonPath>[JsonPath('defaults'), JsonPath('presets')],
  );

  @override
  List<PartGroup> get parts => _parts;
  static final List<PartGroup> _parts = <PartGroup>[
    PartGroup(
      id: collectionsId,
      label: const Words('Collections'),
      // The default values and the presets of a collection stand in different
      // places, so its place is the file.
      list: JsonPath.document,
      fixed: true,
      ordered: false,
      entries: (PropertyContext _) => <PartEntry>[
        for (final String collection in _collections)
          (key: collection, path: JsonPath.document),
      ],
      line: _collectionLine,
      page: collectionPage,
      jsonOf: (PropertyContext part) =>
          part.value(presetValues(presetPlaceOf(part.part))) ??
          const <String, Object?>{},
      below: <PartGroup>[_presets],
    ),
  ];

  /// In the order in which the library lists their documents.
  static final List<String> _collections = <String>[
    for (final KindInfo info in kindInfos)
      for (final MapEntry<String, WorkspaceDocKind> entry
          in presetKinds.entries)
        if (entry.value == info.kind) entry.key,
  ];

  static PartLine _collectionLine(PropertyContext part) {
    final String collection = part.part.key;
    return PartLine(
      collectionName(collection),
      leading: DocumentTypeRegistry.of(presetKinds[collection]!).railIcon(),
      muted:
          part.value(presetValues(presetPlaceOf(part.part))) == null &&
          presetNames(part, collection).isEmpty,
    );
  }

  static final PartGroup _presets = PartGroup(
    id: presetsId,
    label: const Words('Named presets'),
    list: const JsonPath('presets'),
    ordered: false,
    entries: (PropertyContext collection) => <PartEntry>[
      for (final String name in presetNames(collection, collection.part.key))
        (
          key: name,
          path: const JsonPath('presets').key(collection.part.key).key(name),
        ),
    ],
    line: (PropertyContext preset) => PartLine(
      preset.part.key,
      icon: ArcaneIcon.bookmark,
      note: switch (preset.value(const JsonPath('extends'))) {
        final String parent when parent.isNotEmpty => parent,
        _ => null,
      },
    ),
    page: presetPage,
    add: <PartAdd>[
      PartAdd.by(
        const Words('Preset'),
        icon: ArcaneIcon.plus,
        run: (PropertyContext collection) {
          askPresetName(collection, collection.part.key);
          return null;
        },
      ),
    ],
    copyName: (PropertyContext preset, Set<String> taken) {
      askPresetName(
        preset,
        presetPlaceOf(preset.part).collection,
        suggested: nextName(preset.part.key, taken),
        value: preset.value(JsonPath.document),
      );
      return null;
    },
  );
}
