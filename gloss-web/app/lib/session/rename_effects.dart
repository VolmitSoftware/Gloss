import '../doctype/doctype.dart';
import '../l10n/hui_localizations.dart';
import '../state/workspace.dart';

/// What leads to a menu and changes with its id, in words, and why the
/// change cannot be made.
({String? effects, String? problem}) renameEffects(
  Workspace workspace,
  WorkspaceDoc document,
  String next,
) {
  if (document.kind != DocumentTypes.menu.kind) {
    return (effects: null, problem: null);
  }
  int links = 0, maps = 0;
  for (final WorkspaceDoc other in workspace.docs) {
    final MenuRenameRewrite rewrite = DocumentTypeRegistry.of(other.kind)
        .rewriteForMenuRename(other, document.runtimeId!, next);
    if (rewrite.failure case final String failure) {
      return (effects: null, problem: failure);
    }
    links += rewrite.navigationLinks;
    if (rewrite.panelRoots > 0) maps++;
  }
  final List<String> parts = <String>[
    if (links > 0)
      huiPlural(
        'rename.menu_links',
        links,
        oneEnglish: '{count} menu link',
        otherEnglish: '{count} menu links',
      ),
    if (maps > 0)
      huiPlural(
        'rename.flow_maps',
        maps,
        oneEnglish: '{count} flow map',
        otherEnglish: '{count} flow maps',
      ),
  ];
  return (effects: parts.isEmpty ? null : parts.join(', '), problem: null);
}
