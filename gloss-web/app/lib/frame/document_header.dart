import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/problem_count.dart';
import '../code/code_actions.dart';
import '../commands/commands.dart';
import '../l10n/hui_localizations.dart';
import '../property/specs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'code_letters.dart';
import 'document_menu.dart';
import 'document_words.dart';
import 'reading_order.dart';
import 'tool.dart';

/// Names the open document and has its tabs and what is done with the whole
/// of it. It is one line while the middle has room for that, else two.
class DocumentHeader extends StatelessWidget {
  const DocumentHeader({super.key});

  static const String tabsId = 'document';

  /// The button that folds the dock has the focus again after Escape.
  static const String dockButton = 'dock-button';

  /// Below this width of the middle the tabs stand under the name.
  static const double oneLineFrom = 560;

  @override
  Widget build(BuildContext context) => WatchOpen<_Seen>(
    also: (EditorSession session, OpenWorkspace open) => <Listenable>[
      session.attention,
    ],
    pick: _Seen.of,
    builder: (BuildContext context, OpenWorkspace open, _Seen seen) {
      final EditorSession session = EditorScope.of(context);
      final WorkspaceDoc? document = open.workspace.active;
      if (document == null) return const SizedBox.shrink();
      final Widget name = _Name(document: document, seen: seen);
      final List<Widget> start = <Widget>[
        if (open.previous case final WorkspaceDoc previous)
          WorkToolButton(
            WorkTool(
              huiText('Back to {name}', <String, Object?>{
                'name': previous.title,
              }),
              icon: backIcon(context),
              onPressed: open.goBack,
            ),
          ),
      ];
      final List<Widget> end = <Widget>[
        ..._buttons(session, open, seen),
        if (seen.hasDock)
          WorkToolButton(
            toolOf(
              session,
              'view.dock',
              buttonId: dockButton,
              label: session.dockText,
              icon: dockIcon(session),
            ),
          ),
        ArcaneDropdownMenu(
          alignment: DropdownAlignment.right,
          trigger: Button.ghost(
            id: 'document-menu',
            icon: ArcaneIcon.ellipsis(size: IconSize.sm),
            size: ButtonSize.icon,
            semanticLabel: huiText('Document menu'),
          ),
          items: documentMenu(session, document),
        ),
      ];
      final Widget tabs = _Tabs(seen);
      return StyledBox(
        styles: const <BoxStyle>[BoxStyle(shrink: 0)],
        children: seen.oneLine
            ? <Widget>[
                WorkBar.header(
                  start: start,
                  middle: name,
                  end: <Widget>[tabs, ...end],
                ),
              ]
            : <Widget>[
                WorkBar.header(start: start, middle: name, end: end),
                WorkBar.header(middle: tabs),
              ],
      );
    },
  );

  static List<Widget> _buttons(
    EditorSession session,
    OpenWorkspace open,
    _Seen seen,
  ) {
    if (seen.view == EditorView.code && seen.draft && !seen.readOnly) {
      return <Widget>[
        Button.ghost(
          label: huiText('Revert'),
          size: ButtonSize.sm,
          onPressed: () => revertCode(session),
        ),
        Button.outline(
          label: huiText('Apply'),
          size: ButtonSize.sm,
          onPressed: open.applyDraft,
        ),
      ];
    }
    return <Widget>[
      if (!open.isServer && open.store.canTransferDocument)
        WorkOnly.wide(
          child: Button.outline(
            label: huiText('Export'),
            size: ButtonSize.sm,
            onPressed: session.dialogs.export,
          ),
        ),
    ];
  }
}

/// What the header is drawn from.
final class _Seen {
  const _Seen({
    required this.id,
    required this.title,
    required this.kind,
    required this.runtimeId,
    required this.previous,
    required this.view,
    required this.front,
    required this.draft,
    required this.readOnly,
    required this.naming,
    required this.hasDock,
    required this.dockShown,
    required this.oneLine,
    required this.narrow,
    required this.advanced,
    required this.problems,
  });

  static _Seen of(EditorSession session, OpenWorkspace open) {
    final WorkspaceDoc? document = open.workspace.active;
    final EditorUi ui = session.ui;
    return _Seen(
      id: document?.id,
      title: document?.title ?? '',
      kind: document == null ? null : kindBeside(document),
      runtimeId: session.advanced && document != null
          ? idBeside(document)
          : null,
      previous: open.previous?.title,
      view: open.store.view,
      front: ui.sideCovers ? ui.frontPage : null,
      draft: open.hasDraft,
      readOnly: open.readOnly,
      naming:
          ui.renaming?.id == document?.id && ui.renaming?.at == RenameAt.header,
      hasDock: session.hasDock && !ui.sideCovers,
      dockShown: ui.dockShown,
      oneLine: session.middleWidth >= DocumentHeader.oneLineFrom,
      narrow: ui.sideCovers,
      advanced: session.advanced,
      problems: document == null
          ? ProblemCount.none
          : open.problems.countOf(document.id),
    );
  }

  final String? id;
  final String title;
  final String? kind, runtimeId, previous, front;
  final EditorView view;
  final bool draft, readOnly, naming, hasDock, dockShown, oneLine, narrow;
  final bool advanced;
  final ProblemCount problems;

  Object get _all => (
    (id, title, kind, runtimeId, previous, front, view),
    (draft, readOnly),
    (naming, hasDock, dockShown, oneLine, narrow, advanced, problems),
  );

  @override
  bool operator ==(Object other) => other is _Seen && other._all == _all;

  @override
  int get hashCode => _all.hashCode;
}

class _Name extends StatelessWidget {
  const _Name({required this.document, required this.seen});

  final WorkspaceDoc document;
  final _Seen seen;

  /// What does not fit behind the name goes to a line below, out of sight, so
  /// an id is there as a whole or not at all.
  static const BoxStyle _row = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    wrap: true,
    columnGap: Length.px(8),
    rowGap: Length.px(12),
    minWidth: Length.zero,
    grow: 1,
    height: Length.px(32),
    overflowY: BoxOverflow.hidden,
    padding: Insets.all(Length.px(4)),
    on: <BoxOn>[BoxOn(BoxWhen.coarsePointer, BoxStyle(height: Length.px(52)))],
  );
  static const BoxStyle _own = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(6),
    minWidth: Length.zero,
    maxWidth: Length.full,
  );
  static const BoxStyle _name = BoxStyle(
    height: Length.px(24),
    fontSize: Length.px(13),
    leading: 24 / 13,
    padding: Insets.symmetric(horizontal: Length.px(4)),
    corners: BoxCorners.all(Length.px(3)),
    weight: 600,
    minWidth: Length.px(24),
    cursor: BoxCursor.text,
    overflowX: BoxOverflow.hidden,
    whiteSpace: WhiteSpace.nowrap,
    ellipsis: true,
  );
  static const BoxStyle _beside = BoxStyle(
    shrink: 0,
    whiteSpace: WhiteSpace.nowrap,
  );

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      styles: const <BoxStyle>[_row],
      children: <Widget>[
        StyledBox(
          styles: <BoxStyle>[_own, if (seen.naming) const BoxStyle(grow: 1)],
          children: <Widget>[
            StyledBox(
              styles: <BoxStyle>[BoxStyle(color: c.muted, shrink: 0)],
              semantics: BoxSemantics.decoration,
              children: <Widget>[
                session.open!.store.docType.railIcon().sized(IconSize.sm),
              ],
            ),
            if (seen.naming)
              WorkNameField(
                name: document.title,
                label: huiText('Name'),
                returnTo: 'document-name',
                onDone: (String? name) {
                  session.ui.endRename();
                  if (name != null) session.documents.rename(document.id, name);
                },
              )
            else if (seen.readOnly)
              StyledBox.text(document.title, styles: const <BoxStyle>[_name])
            else
              StyledBox(
                id: 'document-name',
                tag: BoxTag.button,
                onTap: () => session.ui.rename(document.id),
                semantics: BoxSemantics(
                  label: huiText('Rename {name}', <String, Object?>{
                    'name': document.title,
                  }),
                ),
                title: document.title,
                styles: <BoxStyle>[
                  _name,
                  BoxStyle(
                    on: <BoxOn>[
                      BoxOn(BoxWhen.hovered, BoxStyle(background: c.hover)),
                      const BoxOn(
                        BoxWhen.coarsePointer,
                        BoxStyle(minHeight: Length.px(44)),
                      ),
                    ],
                  ),
                ],
                children: <Widget>[TextRun(document.title)],
              ),
          ],
        ),
        if (seen.kind case final String kind when !seen.naming)
          StyledBox.text(
            kind,
            styles: <BoxStyle>[
              _beside,
              BoxStyle(color: c.muted, fontSize: const Length.px(12)),
            ],
          ),
        if (seen.runtimeId case final String id when !seen.naming)
          StyledBox.text(
            id,
            styles: <BoxStyle>[
              _beside,
              codeLetters(context),
              BoxStyle(color: c.muted),
            ],
          ),
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs(this.seen);

  final _Seen seen;

  static const String _page = 'page:';

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final KindSpec? spec = session.spec;
    final EditorStore store = session.open!.store;
    final List<DockPage> beside = <DockPage>[
      if (seen.narrow) ...?spec?.dockPages,
    ];
    // One page may stand beside both tabs in the dock. It gets one tab here.
    final DockPage? play = seen.narrow && !beside.contains(spec?.playPage)
        ? spec?.playPage
        : null;
    WorkTab<String> pageTab(DockPage page) =>
        WorkTab<String>('$_page${page.id}', page.label.text);
    return WorkTabs<String>(
      id: DocumentHeader.tabsId,
      label: huiText('View'),
      selected: seen.front == null ? seen.view.name : '$_page${seen.front}',
      onSelected: (String tab) {
        if (tab.startsWith(_page)) {
          session.ui.frontPage = tab.substring(_page.length);
          return;
        }
        session.showView(EditorView.values.byName(tab));
      },
      tabs: <WorkTab<String>>[
        for (final EditorView view
            in store.availableViews) ...<WorkTab<String>>[
          WorkTab<String>(
            view.name,
            viewLabel(view),
            mark: switch (view) {
              EditorView.properties when seen.problems.isNotEmpty => WorkCount(
                seen.problems.shown,
                tone: seen.problems.tone,
                label: seen.problems.text,
              ),
              EditorView.code when seen.draft => WorkMark(
                huiText('Text not applied'),
                tone: WorkTone.accent,
              ),
              _ => null,
            },
          ),
          if (view == EditorView.properties)
            for (final DockPage page in beside) pageTab(page),
          if (view == EditorView.preview && play != null) pageTab(play),
        ],
      ],
    );
  }
}
