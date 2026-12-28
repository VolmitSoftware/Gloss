import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';
import '../state/editor_store.dart';
import 'json_path.dart';
import 'part_tree.dart';
import 'property_context.dart';
import 'specs.dart';

/// What can be done with [part]: the "..." of its header in Properties and the
/// menu of its row in Contents.
List<ArcaneMenuItem> partMenu(PartTree parts, OpenPart part) {
  final PartContext context = part.context;
  final PartGroup? group = part.group;
  final bool writes = !context.locked && part.isEntry;
  final List<PartAction> actions = <PartAction>[
    for (final PartAction action in group?.actions ?? const <PartAction>[])
      if ((context.advanced || !action.advanced) &&
          (action.shownWhen?.call(context) ?? true))
        action,
  ];
  return <ArcaneMenuItem>[
    if (writes)
      MenuItemAction(
        label: huiText('Duplicate'),
        icon: ArcaneIcon.copy(size: IconSize.sm),
        onSelect: () => parts.duplicate(part),
      ),
    if (group != null)
      MenuItemAction(
        label: huiText('Copy JSON'),
        icon: ArcaneIcon.clipboardCopy(size: IconSize.sm),
        onSelect: () => unawaited(
          context.session.copy(
            const JsonEncoder.withIndent('  ').convert(
              group.jsonOf?.call(context) ?? context.value(JsonPath.document),
            ),
            done: huiText('Copied the JSON'),
          ),
        ),
      ),
    if (context.workspace.store.supportsView(EditorView.code) &&
        context.workspace.store.view != EditorView.code)
      MenuItemAction(
        label: huiText('Show in Code'),
        icon: ArcaneIcon.code(size: IconSize.sm),
        onSelect: () => _showInCode(part),
      ),
    if (!context.locked)
      for (final PartAction action in actions)
        MenuItemAction(
          label: action.label.text,
          icon: action.icon?.call(size: IconSize.sm),
          onSelect: () => action.run(context),
        ),
    if (writes) ...<ArcaneMenuItem>[
      const MenuItemSeparator(),
      MenuItemAction(
        label: huiText('Delete'),
        icon: ArcaneIcon.trash2(size: IconSize.sm),
        destructive: true,
        onSelect: () => parts.delete(part),
      ),
    ],
  ];
}

void _showInCode(OpenPart part) {
  final EditorSession session = part.context.session;
  session.ui
    ..openPart(part.ref, reveal: part.context.root)
    ..sideDrawer = false;
  session.showView(EditorView.code);
}

/// The parts of the document as a menu: the way from one to the other while
/// Contents is not in sight.
List<ArcaneMenuItem> partsMenu(PartTree parts, PartRef open) {
  MenuItemRadio line(PartRef ref, String label) => MenuItemRadio(
    group: 'parts',
    value: '$ref',
    label: label,
    selected: ref == open,
    onChanged: (String _) => parts.document.session.ui.openPart(ref),
  );
  MenuItemRadio entry(OpenPart part, {String? under}) => line(
    part.ref,
    under == null ? part.line.name : '$under / ${part.line.name}',
  );

  return <ArcaneMenuItem>[
    line(PartRef.document, wholeName(parts)),
    for (final PartGroup group in parts.groups)
      if (parts.entries(group) case final List<OpenPart> entries
          when entries.isNotEmpty) ...<ArcaneMenuItem>[
        MenuItemLabel(label: group.label.text),
        for (final OpenPart part in entries) ...<ArcaneMenuItem>[
          entry(part),
          for (final PartGroup below in group.below)
            if (parts.document.advanced || !below.advanced)
              for (final OpenPart inner in parts.entries(below, within: part))
                entry(inner, under: part.line.name),
        ],
      ],
  ];
}
