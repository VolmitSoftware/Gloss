import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../config/kind_groups.dart' show kindSingular;
import '../../frame/dock_title.dart';
import '../../frame/document_body.dart' show column;
import '../../frame/document_words.dart' show sameWords;
import '../../frame/reading_order.dart';
import '../../l10n/hui_localizations.dart';
import '../../library/row_parts.dart';
import '../../property/property_page.dart';
import '../../session/editor_scope.dart';
import '../../session/editor_session.dart';
import '../../session/open_workspace.dart';
import '../../session/watch.dart';
import '../../state/workspace.dart';
import 'world_list.dart';

/// Beside the World: the settings of the document that was pressed, or the list
/// of all of them.
class WorldDock extends StatelessWidget {
  const WorldDock({super.key});

  @override
  Widget build(BuildContext context) => WatchOpen<(String?, String?, bool)>(
    pick: (EditorSession session, OpenWorkspace open) {
      final String? id = session.ui.worldPick;
      return (
        id,
        id == null ? null : open.workspace.byId(id)?.title,
        session.ui.sideCovers,
      );
    },
    builder:
        (
          BuildContext context,
          OpenWorkspace open,
          (String?, String?, bool) seen,
        ) {
          final (String? id, String? _, bool narrow) = seen;
          final WorkspaceDoc? picked = id == null
              ? null
              : open.workspace.byId(id);
          return StyledBox(
            styles: const <BoxStyle>[column],
            children: <Widget>[
              if (picked != null)
                _Picked(picked)
              else if (!narrow)
                WorkBar.header(middle: DockTitle(huiText('What you see'))),
              WorkFade(
                show: picked?.id ?? '',
                fills: true,
                child: picked == null
                    ? const WorldList()
                    : const PropertyPage(),
              ),
            ],
          );
        },
  );
}

/// The name of the picked document, the way back to the list and the one to its
/// own page.
class _Picked extends StatelessWidget {
  const _Picked(this.document);

  final WorkspaceDoc document;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final String kind = kindSingular(document.kind);
    return WorkBar.header(
      start: <Widget>[
        WorkToolButton(
          WorkTool(
            huiText('What you see'),
            icon: backIcon(context),
            onPressed: () => session.pickInWorld(null),
          ),
        ),
      ],
      middle: Fills(
        child: RowText(
          document.title,
          note: sameWords(kind, document.title) ? null : kind,
          strong: true,
        ),
      ),
      end: <Widget>[
        Button.ghost(
          label: huiTextKey('action.open', 'Open'),
          size: ButtonSize.sm,
          onPressed: () => session.documents.open(document.id),
        ),
      ],
    );
  }
}
