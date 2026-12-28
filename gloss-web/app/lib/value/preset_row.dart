import 'package:arcane_ui/arcane_ui.dart';

import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../logic/document_preset_choice.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/rows/property_row.dart';
import '../property/specs.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';

/// The preset that fills what the document leaves out.
final class PresetRow extends RowSpec {
  const PresetRow(
    super.path,
    super.label, {
    super.help,
    super.advanced,
    super.shownWhen = _hasCollection,
    super.onWrite,
  });

  /// Whether the workspace has presets, or the document names one.
  static bool _hasCollection(PropertyContext context) {
    final Workspace workspace = context.workspace.workspace;
    return context.text(const JsonPath('preset')).isNotEmpty ||
        workspace.active?.presetContext != null ||
        workspace.docs.any(
          (WorkspaceDoc doc) => doc.kind == DocumentTypes.presets.kind,
        );
  }

  /// The names come from another document.
  @override
  Object? watch(PropertyContext context) => <Object?>[
    super.watch(context),
    context.workspace.workspace.active?.presetContext,
    for (final WorkspaceDoc doc in context.workspace.workspace.docs)
      if (doc.kind == DocumentTypes.presets.kind) doc.json,
  ];

  @override
  Widget build(PropertyContext context) {
    final EditorStore store = context.workspace.store;
    final DocumentPresetChoice? choice = documentPresetChoice(store);
    if (choice == null) return const SizedBox.shrink();
    return PropertyRow(
      context,
      this,
      note: choice.error == null
          ? null
          : huiText(
              'Preset catalog cannot be read: {message}',
              <String, Object?>{'message': choice.error},
            ),
      (RowEdit edit) => ArcaneSelect(
        id: edit.id,
        ariaLabel: edit.label,
        disabled: edit.locked || choice.error != null,
        value: choice.selected,
        options: <ArcaneSelectOption>[
          ArcaneSelectOption(
            value: '',
            label: huiText('Collection defaults only'),
          ),
          for (final String name in choice.names)
            ArcaneSelectOption(value: name, label: name),
        ],
        // The preset changes what the whole document has, so it is read anew.
        onChanged: (String name) {
          store.applyCode(choice.withPreset(name));
          edit.refuse(store.codeError);
          store.clearCodeError();
        },
      ),
    );
  }
}
