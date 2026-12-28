import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import 'code_drafts.dart';

/// Takes the text of the document again. What was typed is not in the history
/// of the document, so the answer brings it back.
void revertCode(EditorSession session) {
  final OpenWorkspace? open = session.open;
  final String? id = open?.workspace.activeId;
  final CodeDraft? draft = id == null ? null : open!.drafts.of(id);
  if (open == null || id == null || draft == null) return;
  open.revertDraft();
  session.catchFocus(Places.code);
  session.messages.undoWhile(
    huiText('Discarded the text'),
    () => open.drafts.park(id, draft.text, base: draft.base),
    on: open.drafts,
    holds: () => !open.drafts.has(id),
    slot: 'code',
  );
}
