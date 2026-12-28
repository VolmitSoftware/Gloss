import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';

import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../session/document_actions.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../state/workspace.dart';

/// What can be done with [document]: the menu of its row in the Library and
/// the "..." of its header.
///
/// [at] says where the field for a new name opens.
List<ArcaneMenuItem> documentMenu(
  EditorSession session,
  WorkspaceDoc document, {
  RenameAt at = RenameAt.header,
}) {
  final OpenWorkspace open = session.open!;
  final DocumentActions actions = session.documents;
  final DocumentTypeAdapter type = DocumentTypeRegistry.of(document.kind);
  final bool writes = !open.readOnly;
  final String id = document.id;
  final bool transfers = actions.canTransfer(document);
  return <ArcaneMenuItem>[
    if (id != open.workspace.activeId ||
        session.ui.inWorld) ...<ArcaneMenuItem>[
      MenuItemAction(
        label: huiTextKey('action.open', 'Open'),
        icon: ArcaneIcon.fileText(size: IconSize.sm),
        onSelect: () => actions.open(id),
      ),
      const MenuItemSeparator(),
    ],
    if (writes) ...<ArcaneMenuItem>[
      MenuItemAction(
        label: huiText('Rename'),
        icon: ArcaneIcon.pencil(size: IconSize.sm),
        shortcut: 'F2',
        onSelect: () => session.ui.rename(id, at: at),
      ),
      if (session.advanced && type.hasRuntimeId && type.fixedRuntimeId == null)
        MenuItemAction(
          label: huiText('Change runtime id'),
          icon: ArcaneIcon.idCard(size: IconSize.sm),
          onSelect: () => session.dialogs.runtimeId(id),
        ),
      if (actions.canDuplicate(document))
        MenuItemAction(
          label: huiText('Duplicate'),
          icon: ArcaneIcon.copy(size: IconSize.sm),
          onSelect: () => actions.duplicate(id),
        ),
      MenuItemAction(
        label: huiText('Move to folder'),
        icon: ArcaneIcon.folderInput(size: IconSize.sm),
        onSelect: () => session.dialogs.move(<String>[id]),
      ),
      if (actions.canRandomize(document))
        MenuItemAction(
          label: huiText('Randomize'),
          icon: ArcaneIcon.dices(size: IconSize.sm),
          onSelect: () => actions.randomize(id),
        ),
      const MenuItemSeparator(),
    ],
    MenuItemAction(
      label: huiText('Copy link'),
      icon: ArcaneIcon.link(size: IconSize.sm),
      onSelect: () => unawaited(actions.copyLink(id)),
    ),
    if (transfers) ...<ArcaneMenuItem>[
      MenuItemAction(
        label: huiText('Copy JSON'),
        icon: ArcaneIcon.clipboardCopy(size: IconSize.sm),
        onSelect: () => unawaited(actions.copyJson(id)),
      ),
      MenuItemAction(
        label: huiText('Export'),
        icon: ArcaneIcon.download(size: IconSize.sm),
        onSelect: () => id == open.workspace.activeId
            ? session.dialogs.export()
            : unawaited(actions.download(id)),
      ),
    ],
    if (open.isServer)
      MenuItemAction(
        label: huiText('Server versions'),
        icon: ArcaneIcon.history(size: IconSize.sm),
        onSelect: () => session.dialogs.versions(id),
      ),
    if (writes) ...<ArcaneMenuItem>[
      const MenuItemSeparator(),
      MenuItemAction(
        label: huiText('Delete'),
        icon: ArcaneIcon.trash2(size: IconSize.sm),
        destructive: true,
        onSelect: () => actions.delete(id),
      ),
    ],
  ];
}
