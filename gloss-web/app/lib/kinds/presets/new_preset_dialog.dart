import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/dialog_box.dart';
import '../../frame/dialogs.dart';
import '../../l10n/hui_localizations.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import '../../session/editor_ui.dart';
import 'preset_rows.dart';

/// Why a preset of a collection that has [taken] cannot be called [name], or
/// null.
String? presetNameProblem(String name, Iterable<String> taken) =>
    name.isEmpty ||
        name.contains('/') ||
        name.contains(r'\') ||
        name.contains('..')
    ? huiText('Enter a name without slashes or consecutive dots.')
    : taken.contains(name)
    ? huiText('That preset name already exists in this collection.')
    : null;

/// Asks for the name of a new preset. Documents point to it by that name, so
/// it is given once and stays.
void askPresetName(
  PropertyContext part,
  String collection, {
  String suggested = '',
  Object? value = const <String, Object?>{'values': <String, Object?>{}},
}) => part.session.ui.open(
  EditorDialog(
    'new-preset',
    (void Function() _) => NewPresetDialog(
      part: part,
      collection: collection,
      suggested: suggested,
      value: value,
    ),
  ),
);

class NewPresetDialog extends StatefulWidget {
  const NewPresetDialog({
    required this.part,
    required this.collection,
    required this.suggested,
    required this.value,
    super.key,
  });

  final PropertyContext part;
  final String collection, suggested;

  /// What the file gets under the name.
  final Object? value;

  @override
  State<NewPresetDialog> createState() => _NewPresetDialogState();
}

class _NewPresetDialogState extends State<NewPresetDialog> {
  static const String _field = 'new-preset-name';

  late String _text = widget.suggested;

  /// Why the last try failed. A name is not judged while it is typed.
  String? _refused;

  void _add() {
    final PropertyContext part = widget.part;
    final String name = _text.trim();
    final String? problem =
        presetNameProblem(name, presetNames(part, widget.collection)) ??
        part.document.write(
          const JsonPath('presets').key(widget.collection).key(name),
          widget.value,
          step: 'add preset',
        );
    if (problem != null) {
      setState(() => _refused = problem);
      return;
    }
    DialogScope.of(context).close();
    part.session.editPart(
      PartRef(
        presetsId,
        name,
        within: PartRef(collectionsId, widget.collection),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DialogBox(
    title: huiText('Add preset'),
    width: 420,
    actions: <Widget>[
      Button.outline(
        label: huiText('Cancel'),
        onPressed: DialogScope.of(context).close,
      ),
      Button(label: huiText('Add'), onPressed: _add),
    ],
    child: WorkProperties(
      children: <Widget>[
        WorkProperty(
          label: huiText('Collection'),
          control: StyledBox.text(collectionName(widget.collection)),
        ),
        WorkProperty(
          label: huiText('Name'),
          controlId: _field,
          problem: _refused,
          control: WorkText(
            id: _field,
            value: _text,
            label: huiText('Name'),
            code: true,
            autofocus: true,
            onChanged: (String text) => setState(() {
              _text = text;
              _refused = null;
            }),
            onSubmitted: (String _) => _add(),
          ),
        ),
      ],
    ),
  );
}
