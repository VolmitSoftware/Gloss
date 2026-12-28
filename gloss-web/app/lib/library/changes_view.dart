import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_handler.dart';
import '../config/kind_groups.dart';
import '../doctype/doctype.dart';
import '../attention/connection_words.dart';
import '../frame/document_body.dart' show column;
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart';
import '../problems/problem_index.dart';
import '../services/editor_sync.dart';
import '../services/editor_sync_controller.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'row_parts.dart';

/// What Publish writes and deletes on the server, and which documents need a
/// choice first.
class ChangesView extends StatelessWidget {
  const ChangesView({super.key});

  static const String writes = 'changes-writes', deletes = 'changes-deletes';

  @override
  Widget build(BuildContext context) => WatchOpen<Object>(
    also: (EditorSession session, OpenWorkspace open) => <Listenable>[
      ?open.sync,
      session.attention,
      open.problems,
    ],
    pick: (EditorSession session, OpenWorkspace open) {
      final EditorSyncController? sync = open.sync;
      return sync == null
          ? 0
          : (
              session.attention.marksRevision,
              open.workspace.contentRevision,
              open.workspace.activeId,
              open.images.revision,
              sync.pendingChangeCount,
              sync.choiceCount,
              sync.status,
              sync.reads,
              sync.documentCount,
              sync.firstListing,
              session.ui.groupRevision,
              open.readOnly,
            );
    },
    builder: (BuildContext context, OpenWorkspace open, Object _) {
      final EditorSyncController? sync = open.sync;
      return sync == null
          ? const SizedBox.shrink()
          : _Changes(EditorScope.of(context), open, sync);
    },
  );
}

class _Changes extends StatelessWidget {
  _Changes(this.session, this.open, this.sync) : all = sync.changes;

  final EditorSession session;
  final OpenWorkspace open;
  final EditorSyncController sync;
  final List<SyncChange> all;

  /// The choices stay in sight, and leave room for the rest.
  static const BoxStyle _choicesBox = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    shrink: 0,
    maxHeight: Length.percent(60),
    overflowY: BoxOverflow.auto,
    padding: Insets.symmetric(horizontal: Length.px(6), vertical: Length.px(4)),
  );

  @override
  Widget build(BuildContext context) {
    final List<SyncChange> choices = <SyncChange>[
      for (final SyncChange change in all)
        if (change.state.needsChoice) change,
    ];
    final ({List<SyncChange> writes, List<SyncChange> deletes}) sends =
        reviewGroups(<SyncChange>[
          for (final SyncChange change in all)
            if (!change.state.needsChoice) change,
        ]);
    return StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        _Top(sync),
        if (sync.firstListing)
          WorkLoading(huiText('Loading'))
        else if (all.isEmpty)
          WorkEmpty(
            title: huiText('No changes to publish'),
            icon: ArcaneIcon.circleCheck,
          )
        else ...<Widget>[
          if (choices.isNotEmpty)
            StyledBox(
              styles: const <BoxStyle>[_choicesBox],
              children: <Widget>[
                WorkHeading(huiText('Needs a choice'), tag: BoxTag.h3),
                WorkList(
                  label: huiText('Needs a choice'),
                  words: KitWords.list,
                  onKey: _onKey,
                  children: <Widget>[
                    for (final SyncChange change in choices) _choice(change),
                  ],
                ),
              ],
            ),
          if (sends.writes.isNotEmpty || sends.deletes.isNotEmpty)
            StyledBox(
              styles: const <BoxStyle>[listRoom],
              children: <Widget>[_list(sends.writes, sends.deletes)],
            ),
        ],
      ],
    );
  }

  // --- the lists of what is sent ----------------------------------------------------

  bool _onKey(KeyPress press, String _) => KeyCommands(session).letter(press);

  Widget _list(List<SyncChange> writes, List<SyncChange> deletes) {
    final List<WorkRow Function()> rows = <WorkRow Function()>[];
    final List<String> ids = <String>[];
    void group(String id, String name, List<SyncChange> changes) {
      if (changes.isEmpty) return;
      final bool shows = session.ui.groupOpen(id) ?? true;
      ids.add(id);
      rows.add(
        () => WorkRow(
          id: id,
          name: name,
          content: RowText(name, strong: true),
          expanded: shows,
          onExpand: (bool open) => session.ui.setGroup(id, open),
          marks: <Widget>[WorkCount(changes.length)],
        ),
      );
      if (!shows) return;
      for (final SyncChange change in changes) {
        ids.add('change-${change.key}');
        rows.add(() => _row(change, depth: 1));
      }
    }

    group(ChangesView.writes, huiText('Publish writes'), writes);
    group(ChangesView.deletes, huiText('Publish deletes'), deletes);
    return WorkLongList(
      label: huiText('Changes'),
      words: KitWords.list,
      onKey: _onKey,
      ids: ids,
      row: (int index) => rows[index](),
    );
  }

  WorkspaceDoc? _documentOf(SyncChange change) => switch (change.docId) {
    final String id => open.workspace.byId(id),
    null => null,
  };

  Widget? _iconOf(SyncChange change, WorkspaceDoc? document) {
    if (change.image) return ArcaneIcon.image(size: IconSize.sm);
    final WorkspaceDocKind? kind = document?.kind ?? _kindOf(change.kind);
    return kind == null ? null : DocumentTypeRegistry.of(kind).railIcon();
  }

  /// A deleted document is known by what the server calls its kind.
  static WorkspaceDocKind? _kindOf(String wire) {
    for (final DocumentTypeAdapter type in DocumentTypeRegistry.all) {
      if (type.syncWireKind == wire) return type.kind;
    }
    return null;
  }

  String _nameOf(SyncChange change, WorkspaceDoc? document) =>
      document?.title ?? change.name;

  WorkRow _row(SyncChange change, {int depth = 0, bool tools = true}) {
    final WorkspaceDoc? document = _documentOf(change);
    final WorkspaceDocKind? kind = document?.kind ?? _kindOf(change.kind);
    return WorkRow(
      id: 'change-${change.key}',
      depth: depth,
      name: _nameOf(change, document),
      content: change.image || kind == null
          ? null
          : RowText(_nameOf(change, document), note: kindSingular(kind)),
      leading: _iconOf(change, document),
      active: document != null && document.id == open.workspace.activeId,
      note: _noteOf(change, document),
      onTap: change.image
          ? session.dialogs.images
          : document == null
          ? null
          : () => _open(document.id),
      marks: <Widget>[?_markOf(change.state)],
      menu: tools ? _menu(change) : const <ArcaneMenuItem>[],
      menuLabel: KitWords.menuOf,
    );
  }

  void _open(String id) {
    session.documents.open(id);
    if (session.ui.sideCovers) session.ui.sideDrawer = false;
  }

  static Widget? _markOf(SyncDocState state) => switch (state) {
    SyncDocState.changedHere => WorkMark(state.label, tone: WorkTone.accent),
    SyncDocState.added => const AddedMark(),
    SyncDocState.deleted => WorkMark(
      state.label,
      tone: WorkTone.problem,
      icon: ArcaneIcon.trash2,
    ),
    SyncDocState.changedOnServer || SyncDocState.conflict => const ChoiceMark(),
  };

  /// Why the last publish left it here.
  String? _noteOf(SyncChange change, WorkspaceDoc? document) {
    if (sync.binding.conflicts[change.key] case final String reason) {
      return switch (reason) {
        'deleted' => huiText('Deleted on the server'),
        'exists' => huiText('The server already has this id'),
        _ => huiText('Kept the server copy'),
      };
    }
    if (sync.refusal == null || document == null) return null;
    for (final Problem problem in open.problems.problemsOf(document.id)) {
      if (problem.byServer && problem.severity == HuiSeverity.error) {
        return problem.issue.message;
      }
    }
    return null;
  }

  List<ArcaneMenuItem> _menu(SyncChange change) {
    // The server has no copy of what it was never sent.
    if (open.readOnly || !sync.reads || change.state == SyncDocState.added) {
      return const <ArcaneMenuItem>[];
    }
    return <ArcaneMenuItem>[
      MenuItemAction(
        label: huiText('Use server copy'),
        icon: ArcaneIcon.cloudDownload(size: IconSize.sm),
        onSelect: () => _useServer(change),
      ),
    ];
  }

  void _useServer(SyncChange change) =>
      unawaited(session.attention.useServerCopy(change));

  // --- what needs a choice ------------------------------------------------------------

  static const BoxStyle _choiceBox = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    padding: Insets.only(bottom: Length.px(6)),
  );
  static const BoxStyle _answers = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(6),
    rowGap: Length.px(6),
    padding: Insets.only(
      top: Length.px(4),
      left: Length.px(8),
      right: Length.px(8),
    ),
  );

  Widget _choice(SyncChange change) {
    final String name = _nameOf(change, _documentOf(change));
    return StyledBox(
      key: ValueKey<String>(change.key),
      styles: const <BoxStyle>[_choiceBox],
      children: <Widget>[
        _row(change, tools: false),
        if (!open.readOnly)
          StyledBox(
            styles: const <BoxStyle>[_answers],
            children: <Widget>[
              Button.outline(
                label: huiText('Keep mine'),
                semanticLabel: '${huiText('Keep mine')}, $name',
                size: ButtonSize.sm,
                onPressed: () => unawaited(sync.keepMine(change.key)),
              ),
              Button.outline(
                label: huiText('Use server copy'),
                semanticLabel: '${huiText('Use server copy')}, $name',
                size: ButtonSize.sm,
                disabled: !sync.reads,
                onPressed: () => _useServer(change),
              ),
            ],
          ),
      ],
    );
  }
}

/// How many documents the server has, and reading it again.
class _Top extends StatelessWidget {
  const _Top(this.sync);

  final EditorSyncController sync;

  @override
  Widget build(BuildContext context) {
    final bool online = sync.connectionStatus.online;
    return ListTop(
      children: <Widget>[
        Fills(
          child: StyledBox.text(
            countsLine(documents: sync.documentCount),
            styles: <BoxStyle>[
              const BoxStyle(padding: Insets.only(start: Length.px(8))),
              BoxStyle(color: WorkColors.of(context).muted),
            ],
          ),
        ),
        Button.ghost(
          label: huiText('Sync'),
          icon: ArcaneIcon.refreshCw(size: IconSize.sm),
          size: ButtonSize.sm,
          disabled: !online || sync.status == EditorSyncStatus.publishing,
          onPressed: () => unawaited(sync.sync()),
        ),
      ],
    );
  }
}
