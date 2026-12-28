import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../l10n/hui_localizations.dart';
import '../../session/way_back.dart';
import '../json_path.dart';
import '../property_context.dart';
import '../specs.dart';
import 'edit_field.dart';
import 'property_row.dart';

/// The `id` of a part, or its name in a map.
///
/// A part is known by it, so it is written when the field is left and the part
/// stays open under its new name.
final class NameRow extends RowSpec {
  const NameRow.id({Words label = const Words('Id'), super.advanced})
    : inMap = false,
      rename = null,
      check = null,
      super(const JsonPath('id'), label, needed: true);

  /// A part that stands under its name in a map. [check] says what is wrong
  /// with a name. [rename] changes it together with what points to it, as one
  /// undo step; without it only the entry gets the new name.
  const NameRow.key({
    Words label = const Words('Name'),
    this.check,
    this.rename,
    super.advanced,
  }) : inMap = true,
       super(const JsonPath('["name"]'), label);

  final bool inMap;
  final String? Function(String name)? check;
  final String? Function(PropertyContext part, String from, String to)? rename;

  /// The name of an entry of a map stands in no value of the part.
  @override
  List<JsonPath> get paths => inMap ? const <JsonPath>[] : super.paths;

  @override
  String nameField(PropertyContext part) =>
      inMap ? 'name-${part.root.text}' : rowId(part, path);

  @override
  Object? watch(PropertyContext context) =>
      inMap ? context.root.last : super.watch(context);

  @override
  Widget build(PropertyContext context) => inMap
      ? _MapName(this, context)
      : PropertyRow(
          context,
          this,
          (RowEdit edit) => _field(
            id: edit.id,
            label: edit.label,
            value: context.text(path),
            locked: edit.locked,
            back: context.session.ui.wayBack,
            onRefused: edit.refuse,
            onText: (String text) {
              final String id = text.trim();
              return id.isEmpty
                  ? huiText('A name cannot be empty.')
                  : edit.write(id);
            },
          ),
        );

  static Widget _field({
    required String id,
    required String label,
    required String value,
    required bool locked,
    required WayBack back,
    required ValueChanged<String?> onRefused,
    required String? Function(String text) onText,
  }) => EditField(
    id: id,
    label: label,
    value: value,
    code: true,
    whenLeft: true,
    locked: locked,
    back: back,
    onRefused: onRefused,
    onText: onText,
  );

  String? _write(PropertyContext part, String name) {
    final String from = '${part.root.last}';
    if (name == from) return null;
    if (name.isEmpty) return huiText('A name cannot be empty.');
    final JsonPath map = part.root.parent!;
    if (part.document.read(map.key(name)) != null) {
      return huiText('{name} is taken.', <String, Object?>{'name': name});
    }
    return check?.call(name) ??
        (rename == null
            ? part.document.rename(map, from, name, step: 'rename part')
            : rename!(part, from, name));
  }
}

class _MapName extends StatefulWidget {
  const _MapName(this.row, this.part);

  final NameRow row;
  final PropertyContext part;

  @override
  State<_MapName> createState() => _MapNameState();
}

class _MapNameState extends State<_MapName> {
  String? _refused;

  @override
  Widget build(BuildContext context) {
    final PropertyContext part = widget.part;
    final String id = widget.row.nameField(part);
    final String label = widget.row.label!.text;
    return WorkProperty(
      label: label,
      controlId: id,
      problem: _refused,
      control: NameRow._field(
        id: id,
        label: label,
        value: '${part.root.last}',
        locked: part.locked,
        back: part.session.ui.wayBack,
        onRefused: (String? reason) {
          if (mounted && reason != _refused) setState(() => _refused = reason);
        },
        onText: (String text) => widget.row._write(part, text.trim()),
      ),
    );
  }
}
