import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/finding.dart';
import '../commands/key_handler.dart';
import '../commands/key_table.dart';
import '../frame/kit_words.dart';
import '../frame/tool.dart' show moveItems;
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../property/json_path.dart';
import '../property/property_context.dart';
import '../property/specs.dart';
import 'entry_list.dart' show EntryLook, EntryName;
import 'inner_rows.dart';
import 'map_rows.dart';

/// The entries of a [MapRows] whose order counts. They open in place and move
/// like the ones of a list.
class MapOrder extends StatelessWidget {
  const MapOrder(
    this.spec,
    this.part, {
    required this.entries,
    required this.length,
    required this.open,
    required this.onOpen,
    required this.onMove,
    required this.onRename,
    required this.onRemove,
    super.key,
  });

  final MapRows spec;
  final PropertyContext part;
  final List<MapEntry<String, Object?>> entries;

  /// How many the map has, also where a search leaves some out.
  final int length;

  /// The one that shows its value to change it.
  final String? open;
  final ValueChanged<String?> onOpen;
  final void Function(int from, int to) onMove;
  final void Function(String from, String to) onRename;
  final ValueChanged<String> onRemove;

  /// The id of the row of an entry at [place].
  static String rowIdOf(JsonPath place) => 'entry-${place.text}';

  static const BoxStyle _body = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
  );

  bool _onKey(KeyPress press, String id) {
    if (KeyCommands(part.session).letter(press)) return true;
    if (part.locked || !KeyTable.of('delete').key.matches(press)) return false;
    for (final MapEntry<String, Object?> entry in entries) {
      if (rowIdOf(part.root.join(spec.path).key(entry.key)) != id) continue;
      onRemove(entry.key);
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => WorkOrder(
    label: spec.label?.text ?? '',
    words: KitWords.list,
    onMove: part.locked || entries.length < length ? null : onMove,
    onKey: _onKey,
    items: <WorkOrderItem>[
      for (final (int index, MapEntry<String, Object?> entry)
          in entries.indexed)
        _item(context, index, entry),
    ],
  );

  WorkOrderItem _item(
    BuildContext context,
    int index,
    MapEntry<String, Object?> entry,
  ) {
    final String name = entry.key;
    final JsonPath place = part.root.join(spec.path).key(name);
    final bool isOpen = open == name;
    final bool moves = !part.locked && entries.length == length;
    final HuiIssue? worst = isOpen ? null : worstBelow(context, place);
    final RowSpec row = spec.value(spec.path.key(name));
    return WorkOrderItem(
      WorkRow(
        id: rowIdOf(place),
        name: name,
        content: EntryName(
          index: index,
          look: EntryLook(name, summary: '${entry.value ?? ''}'),
        ),
        note: worst?.message,
        tone: worst?.severity.tone ?? WorkTone.neutral,
        expanded: isOpen,
        onTap: () => onOpen(isOpen ? null : name),
        onRename: part.locked ? null : (String next) => onRename(name, next),
        renameLabel: huiText('Name'),
        keepsTools: true,
        tools: <Widget>[
          if (!part.locked)
            IconButton(
              icon: ArcaneIcon.x(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Delete'),
              semanticLabel: huiText('Delete {name}', <String, Object?>{
                'name': name,
              }),
              onPressed: () => onRemove(name),
            ),
        ],
        menuLabel: KitWords.menuOf,
        menu: <ArcaneMenuItem>[
          if (!part.locked)
            WorkRenameItem(
              label: huiText('Rename'),
              icon: ArcaneIcon.pencil(size: IconSize.sm),
            ),
          if (moves)
            ...moveItems(up: index > 0, down: index < entries.length - 1),
        ],
      ),
      builder: () => StyledBox(
        semantics: BoxSemantics(role: BoxRole.group, label: name),
        styles: const <BoxStyle>[_body],
        children: <Widget>[
          InnerRows(part, <RowSpec>[row]),
        ],
      ),
    );
  }
}
