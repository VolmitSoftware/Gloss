import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../config/kind_groups.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';

/// The middle while no document is open, with what can be done about it.
class EmptyEditor extends StatelessWidget {
  const EmptyEditor({super.key});

  /// Whether it stands there because every document is only in Advanced.
  static bool pointsToAdvanced(EditorSession session, OpenWorkspace open) =>
      !session.advanced &&
      open.workspace.active == null &&
      open.workspace.docs.isNotEmpty &&
      open.workspace.docs.every(
        (WorkspaceDoc document) => kindIsAdvanced(document.kind),
      );

  @override
  Widget build(BuildContext context) => WatchOpen<Object>(
    also: (EditorSession session, OpenWorkspace open) => <Listenable>[
      open.workspace,
      ?open.sync,
      ?open.sync?.progressChanges,
    ],
    pick: (EditorSession session, OpenWorkspace open) => (
      open.workspace.contentRevision,
      open.readOnly,
      session.advanced,
      session.ui.sideShown,
      open.sync?.progress,
      open.sync?.activeLoading,
    ),
    builder: (BuildContext context, OpenWorkspace open, Object _) {
      final EditorSession session = EditorScope.of(context);
      if (open.sync?.progress case (:final int loaded, :final int total)
          when open.workspace.docs.isEmpty ||
              (open.sync?.firstListing ?? false)) {
        return WorkLoading(
          huiText('Loading {done} of {total} documents', <String, Object?>{
            'done': loaded,
            'total': total,
          }),
        );
      }
      final int hidden = open.workspace.docs.length;
      if (hidden == 0) {
        return WorkEmpty(
          title: huiText('No documents yet'),
          icon: ArcaneIcon.fileText,
          actions: <Widget>[
            if (!open.readOnly) ...<Widget>[
              Button(
                label: huiText('New document'),
                size: ButtonSize.sm,
                onPressed: session.dialogs.newDocument,
              ),
              Button.outline(
                label: huiText('Import'),
                size: ButtonSize.sm,
                onPressed: session.dialogs.import,
              ),
              if (session.documents.canOpenExamples)
                Button.outline(
                  label: huiText('Open the example set'),
                  size: ButtonSize.sm,
                  onPressed: session.documents.openExamples,
                ),
            ],
          ],
        );
      }
      if (pointsToAdvanced(session, open)) {
        return WorkEmpty(
          title: huiPlural(
            'empty.advanced',
            hidden,
            oneEnglish: '{count} document is in Advanced.',
            otherEnglish: '{count} documents are in Advanced.',
          ),
          icon: ArcaneIcon.layers,
          actions: <Widget>[
            Button.outline(
              label: huiText('Switch to Advanced'),
              size: ButtonSize.sm,
              onPressed: () => session.showInAdvanced(session.arrival?.landing),
            ),
          ],
        );
      }
      return WorkEmpty(
        title: huiText('Nothing is open'),
        icon: ArcaneIcon.fileText,
        actions: <Widget>[
          if (!session.ui.sideShown)
            Button.outline(
              label: huiText('Show library'),
              size: ButtonSize.sm,
              onPressed: () => session.ui.showTab(SideTab.library),
            ),
        ],
      );
    },
  );
}
