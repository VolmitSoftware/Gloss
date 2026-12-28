import 'dart:math' as math;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../config/kind_groups.dart';
import '../doctype/doctype.dart';
import '../frame/dialog_box.dart';
import '../frame/dialogs.dart';
import '../frame/document_body.dart' show column;
import '../frame/reading_order.dart';
import '../l10n/hui_localizations.dart';
import '../library/row_parts.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'dialog_parts.dart';
import 'new_document_choice.dart';
import 'store_answers.dart';

/// Chooses a kind and a start, and makes the document.
class NewDocumentDialog extends StatefulWidget {
  const NewDocumentDialog({this.kind, this.folderId, super.key});

  /// The kind that is chosen already.
  final WorkspaceDocKind? kind;

  /// Null is the top level of the workspace.
  final String? folderId;

  @override
  State<NewDocumentDialog> createState() => _NewDocumentDialogState();
}

class _NewDocumentDialogState extends State<NewDocumentDialog> {
  static const int _seedLimit = 2147483647;
  static const String _search = 'new-document-search';
  static const String _firstStart = 'new-start-0';

  static int _freshSeed() => math.Random().nextInt(_seedLimit);

  String _query = '';
  WorkspaceDocKind? _kind;
  int _seed = _freshSeed();

  /// Whether the starts have the screen of a phone.
  bool _atStarts = false;

  @override
  void initState() {
    _kind = widget.kind;
    _atStarts = widget.kind != null;
  }

  static String _kindRow(WorkspaceDocKind kind) => 'new-kind-${kind.name}';

  bool _matches(DocumentTypeAdapter type) {
    final String query = _query.trim().toLowerCase();
    if (query.isEmpty) return true;
    final KindInfo info = kindInfo(type.kind);
    return <String>[
      info.label,
      info.singular,
      info.tip,
    ].any((String text) => text.toLowerCase().contains(query));
  }

  /// The document of a kind that exists only once.
  static WorkspaceDoc? _existing(OpenWorkspace open, DocumentTypeAdapter type) {
    final String? id = type.fixedRuntimeId;
    if (id == null) return null;
    return open.workspace.docs
        .where(
          (WorkspaceDoc document) =>
              document.kind == type.kind && document.runtimeId == id,
        )
        .firstOrNull;
  }

  void _choose(WorkspaceDocKind kind, {bool moves = false}) {
    setState(() {
      _kind = kind;
      _atStarts = true;
    });
    if (!moves) return;
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() {
      if (mounted) window.focus(_firstStart);
    });
  }

  void _backToKinds() {
    final WorkspaceDocKind? kind = _kind;
    setState(() => _atStarts = false);
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() {
      if (mounted && kind != null) window.focus(_kindRow(kind));
    });
  }

  void _create(
    EditorSession session,
    OpenWorkspace open,
    NewDocumentChoice choice,
  ) {
    final EditorStore store = open.store;
    final WorkspaceDoc? existing = _existing(open, choice.type);
    if (existing != null) {
      _replace(session, open, choice, existing);
      return;
    }
    final Set<String> before = <String>{
      for (final WorkspaceDoc document in open.workspace.docs) document.id,
    };
    final ({void result, String? problem}) answer = answered(
      store,
      () => createNewDocument(store, choice, folderId: widget.folderId),
    );
    final WorkspaceDoc? made = open.workspace.docs
        .where((WorkspaceDoc document) => !before.contains(document.id))
        .firstOrNull;
    if (made == null) {
      session.messages.problem(
        answer.problem ?? huiText('The document could not be made'),
      );
      return;
    }
    DialogScope.of(context).close();
    session.leaveWorld();
    // On a phone the list would cover what was just made.
    session.ui.rename(
      made.id,
      at: session.ui.sideCovers || !session.ui.sideShown
          ? RenameAt.header
          : RenameAt.library,
    );
  }

  /// Gives the one document of a kind another content, as one step.
  void _replace(
    EditorSession session,
    OpenWorkspace open,
    NewDocumentChoice choice,
    WorkspaceDoc existing,
  ) {
    final EditorStore store = open.store;
    final DocumentTypeAdapter type = choice.type;
    final ({void result, String? problem}) answer = answered(store, () {
      if (choice.template == null && choice.seed == null) {
        if (store.openDocument(existing.id) &&
            type is GlossDocumentTypeAdapter) {
          store.replaceGlossDoc('change template', type.newBlank());
        }
        return;
      }
      createNewDocument(store, choice, folderId: existing.folderId);
    });
    if (answer.problem case final String problem) {
      session.messages.problem(problem);
      return;
    }
    DialogScope.of(context).close();
    session.leaveWorld();
    session.messages.undoStep(
      huiText('Replaced {name}', <String, Object?>{
        'name': kindSingular(type.kind),
      }),
      store,
      slot: 'document',
    );
  }

  @override
  Widget build(BuildContext context) => WatchOpen<Object>(
    also: (EditorSession _, OpenWorkspace open) => <Listenable>[open.workspace],
    pick: (EditorSession session, OpenWorkspace open) => (
      session.advanced,
      session.ui.sideCovers,
      open.workspace.contentRevision,
    ),
    builder: (BuildContext context, OpenWorkspace open, Object _) =>
        _dialog(EditorScope.of(context), open),
  );

  Widget _dialog(EditorSession session, OpenWorkspace open) {
    final bool narrow = session.ui.sideCovers;
    final List<NewDocumentGroup> groups = <NewDocumentGroup>[
      for (final NewDocumentGroup group in newDocumentGroups(
        NewDocumentStart.blank,
        advanced: session.advanced,
      ))
        if (group.types.any(_matches))
          NewDocumentGroup(group.group, group.types.where(_matches).toList()),
    ];
    final List<WorkspaceDocKind> listed = <WorkspaceDocKind>[
      for (final NewDocumentGroup group in groups)
        for (final DocumentTypeAdapter type in group.types) type.kind,
    ];
    final WorkspaceDocKind? kind = listed.contains(_kind)
        ? _kind
        : listed.firstOrNull;
    final bool starts = !narrow || _atStarts;
    return DialogBox(
      title: huiText('New document'),
      width: 760,
      child: StyledBox(
        styles: const <BoxStyle>[_sides],
        children: <Widget>[
          if (!narrow || !starts || kind == null)
            _Side(
              width: narrow ? null : 290,
              child: _kinds(session, open, groups, listed, kind),
            ),
          if (!narrow && kind != null) const _Line(),
          if (starts && kind != null)
            _Side(child: _starts(session, open, kind, back: narrow)),
        ],
      ),
    );
  }

  static const BoxStyle _sides = BoxStyle(
    display: BoxDisplay.flex,
    columnGap: Length.px(12),
    minWidth: Length.zero,
  );

  static const BoxStyle _apart = BoxStyle(rowGap: Length.px(8));

  Widget _kinds(
    EditorSession session,
    OpenWorkspace open,
    List<NewDocumentGroup> groups,
    List<WorkspaceDocKind> listed,
    WorkspaceDocKind? chosen,
  ) {
    final int hidden = session.advanced
        ? 0
        : kindInfos
              .where(
                (KindInfo info) =>
                    info.advanced &&
                    _matches(DocumentTypeRegistry.of(info.kind)),
              )
              .length;
    final bool toStarts = !session.isRightToLeft;
    return DialogRoom(
      height: 470,
      taken: 90,
      child: StyledBox(
        styles: const <BoxStyle>[column, _apart],
        children: <Widget>[
          WorkSearch(
            id: _search,
            label: huiText('Search kinds'),
            clearLabel: huiText('Clear search'),
            value: _query,
            autofocus: widget.kind == null,
            matches: listed.length,
            onChanged: (String query) => setState(() => _query = query),
            onSubmitted: chosen == null
                ? null
                : () => _choose(chosen, moves: true),
            onKey: (KeyPress press) {
              if (press.key != BoxKey.arrowDown || chosen == null) {
                return false;
              }
              PageWindow.of(context).focus(_kindRow(chosen));
              return true;
            },
          ),
          Fills(
            child: WorkScroll(
              child: groups.isEmpty && hidden == 0
                  ? WorkEmpty(
                      title: huiText('Nothing matches'),
                      icon: ArcaneIcon.search,
                    )
                  : WorkList(
                      label: huiText('Kinds'),
                      onKey: (KeyPress press, String id) {
                        final WorkspaceDocKind? kind = listed
                            .where(
                              (WorkspaceDocKind kind) => _kindRow(kind) == id,
                            )
                            .firstOrNull;
                        if (kind == null ||
                            press.key !=
                                (toStarts
                                    ? BoxKey.arrowRight
                                    : BoxKey.arrowLeft)) {
                          return false;
                        }
                        _choose(kind, moves: true);
                        return true;
                      },
                      children: <Widget>[
                        for (final NewDocumentGroup group
                            in groups) ...<Widget>[
                          WorkHeading(group.group.label, tag: BoxTag.h3),
                          for (final DocumentTypeAdapter type in group.types)
                            WorkRow(
                              id: _kindRow(type.kind),
                              name: kindSingular(type.kind),
                              leading: type.railIcon(),
                              active: type.kind == chosen,
                              marks: <Widget>[
                                if (_existing(open, type) != null)
                                  QuietText(huiText('Exists')),
                              ],
                              onTap: () => _choose(type.kind, moves: true),
                            ),
                        ],
                        if (hidden > 0)
                          advancedRow(
                            session,
                            id: 'new-kinds-advanced',
                            text: huiPlural(
                              'new_document.in_advanced',
                              hidden,
                              oneEnglish: '{count} kind in Advanced',
                              otherEnglish: '{count} kinds in Advanced',
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _starts(
    EditorSession session,
    OpenWorkspace open,
    WorkspaceDocKind kind, {
    required bool back,
  }) {
    final DocumentTypeAdapter type = DocumentTypeRegistry.of(kind);
    final WorkspaceDoc? existing = _existing(open, type);
    final bool random = newDocumentGroups(
      NewDocumentStart.random,
      advanced: true,
    ).any((NewDocumentGroup group) => group.types.contains(type));
    final bool toKinds = !session.isRightToLeft;
    int place = 0;
    String next() => 'new-start-${place++}';
    final WorkspaceFolder? folder = open.workspace.folderById(widget.folderId);
    return DialogRoom(
      height: 470,
      taken: 90,
      child: StyledBox(
        styles: const <BoxStyle>[column],
        children: <Widget>[
          DialogLine(
            children: <Widget>[
              if (back)
                IconButton(
                  icon: backIcon(context)(size: IconSize.sm),
                  size: ButtonSize.iconSm,
                  tooltip: huiText('Kinds'),
                  onPressed: _backToKinds,
                ),
              Expanded(
                child: WorkHeading(
                  kindSingular(kind),
                  tag: BoxTag.h3,
                  actions: <Widget>[
                    if (existing == null && folder != null)
                      QuietText(
                        huiText('In {folder}', <String, Object?>{
                          'folder': folder.title,
                        }),
                      ),
                    WorkTip(kindTip(kind)),
                  ],
                ),
              ),
            ],
          ),
          Fills(
            child: WorkScroll(
              child: WorkList(
                label: huiText('Start with'),
                onKey: (KeyPress press, String _) {
                  if (press.key !=
                      (toKinds ? BoxKey.arrowLeft : BoxKey.arrowRight)) {
                    return false;
                  }
                  if (back) {
                    _backToKinds();
                  } else {
                    PageWindow.of(context).focus(_kindRow(kind));
                  }
                  return true;
                },
                children: <Widget>[
                  if (existing != null) ...<Widget>[
                    WorkRow(
                      id: next(),
                      name: huiText('Open {title}', <String, Object?>{
                        'title': existing.title,
                      }),
                      leading: ArcaneIcon.fileText(size: IconSize.sm),
                      onTap: () {
                        DialogScope.of(context).close();
                        session.documents.open(existing.id);
                      },
                    ),
                    WorkHeading(huiText('Replace with'), tag: BoxTag.h4),
                  ],
                  if (offersBlank(type))
                    WorkRow(
                      id: next(),
                      name: huiText('Blank'),
                      leading: ArcaneIcon.file(size: IconSize.sm),
                      onTap: () =>
                          _create(session, open, NewDocumentChoice(type)),
                    ),
                  for (final DocumentTemplateSection section
                      in type.templateSections) ...<Widget>[
                    if (section.title case final String title)
                      WorkHeading(huiText(title), tag: BoxTag.h4),
                    for (final DocumentTemplate template in section.templates)
                      WorkRow(
                        id: next(),
                        name: huiText(template.name),
                        content: RowText(
                          huiText(template.name),
                          note: switch (template.detail) {
                            final String detail => huiText(detail),
                            null => null,
                          },
                        ),
                        leading: ArcaneIcon.layoutTemplate(size: IconSize.sm),
                        tools: <Widget>[WorkTip(huiText(template.description))],
                        onTap: () => _create(
                          session,
                          open,
                          NewDocumentChoice(type, template: template),
                        ),
                      ),
                  ],
                  if (random)
                    WorkRow(
                      id: next(),
                      name: huiText('Random'),
                      leading: ArcaneIcon.dices(size: IconSize.sm),
                      onTap: () => _create(
                        session,
                        open,
                        NewDocumentChoice(
                          type,
                          seed: session.advanced ? _seed : _freshSeed(),
                        ),
                      ),
                    ),
                  if (random && session.advanced)
                    WorkProperties(
                      depth: 1,
                      children: <Widget>[
                        WorkProperty(
                          label: huiText('Seed'),
                          controlId: 'new-document-seed',
                          tip: huiText(
                            'The same seed and workspace assets reproduce the same document. Undo restores the previous version.',
                          ),
                          tools: <Widget>[
                            IconButton(
                              icon: ArcaneIcon.dices(size: IconSize.sm),
                              size: ButtonSize.iconSm,
                              tooltip: huiText('New seed'),
                              onPressed: () =>
                                  setState(() => _seed = _freshSeed()),
                            ),
                          ],
                          control: WorkNumber(
                            id: 'new-document-seed',
                            label: huiText('Seed'),
                            value: _seed.toDouble(),
                            whole: true,
                            required: true,
                            min: 0,
                            max: _seedLimit.toDouble(),
                            onChanged: (double? value) =>
                                setState(() => _seed = value?.round() ?? _seed),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the two lists.
class _Side extends StatelessWidget {
  const _Side({required this.child, this.width});

  final Widget child;
  final double? width;

  static const BoxStyle _fills = BoxStyle(
    grow: 1,
    basis: Length.zero,
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      width == null ? _fills : BoxStyle(width: Length.px(width!), shrink: 0),
    ],
    children: <Widget>[child],
  );
}

/// The line between them.
class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => StyledBox(
    semantics: BoxSemantics.decoration,
    styles: <BoxStyle>[
      const BoxStyle(shrink: 0),
      BoxStyle(
        border: BoxLines.only(left: BoxLine(1, WorkColors.of(context).divider)),
      ),
    ],
  );
}
