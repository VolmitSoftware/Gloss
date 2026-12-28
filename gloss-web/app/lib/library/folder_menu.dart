import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../state/workspace.dart';
import 'folder_actions.dart';

/// What can be done with [folder]: the menu of its row in the Library.
List<ArcaneMenuItem> folderMenu(
  EditorSession session,
  WorkspaceFolder folder,
) => <ArcaneMenuItem>[
  MenuItemAction(
    label: huiText('New document here'),
    icon: ArcaneIcon.filePlus(size: IconSize.sm),
    onSelect: () => session.dialogs.newDocument(folderId: folder.id),
  ),
  MenuItemAction(
    label: huiText('New folder here'),
    icon: ArcaneIcon.folderPlus(size: IconSize.sm),
    onSelect: () => FolderActions(session).create(parentId: folder.id),
  ),
  const MenuItemSeparator(),
  MenuItemAction(
    label: huiText('Rename'),
    icon: ArcaneIcon.pencil(size: IconSize.sm),
    shortcut: 'F2',
    onSelect: () => session.ui.rename(folder.id, at: RenameAt.library),
  ),
  MenuItemAction(
    label: huiText('Move to folder'),
    icon: ArcaneIcon.folderInput(size: IconSize.sm),
    onSelect: () => session.dialogs.move(<String>[folder.id]),
  ),
  const MenuItemSeparator(),
  MenuItemAction(
    label: huiText('Delete folder'),
    icon: ArcaneIcon.trash2(size: IconSize.sm),
    destructive: true,
    onSelect: () => FolderActions(session).delete(folder.id),
  ),
];
