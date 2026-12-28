import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/connection_words.dart' show countsLine;
import '../attention/problem_count.dart';
import '../frame/dialog_box.dart';
import '../frame/dialogs.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../logic/validation.dart' show HuiIssue;
import '../problems/problems_panel.dart' show ProblemText;
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../state/workspace_route.dart';
import 'dialog_parts.dart';
import 'import_list.dart';

/// Brings files into the workspace: documents, a whole workspace, pictures
/// and the list of custom items of a server.
class ImportDialog extends StatefulWidget {
  const ImportDialog({
    this.files = const <PageFile>[],
    this.handover,
    super.key,
  });

  final List<PageFile> files;

  /// A menu that a server handed over in the address.
  final WorkspaceMenuImportEnvelope? handover;

  static const String pasteId = 'import-paste';

  @override
  State<ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<ImportDialog> {
  ImportList? _list;
  EditorSession? _session;
  String _pasted = '';

  /// The files whose problems are listed.
  final Set<String> _unfolded = <String>{};

  @override
  void didChangeDependencies() {
    if (_list != null) return;
    _session = EditorScope.of(context);
    _list = ImportList(_session!)..addListener(_changed);
    if (widget.files.isNotEmpty) unawaited(_list!.add(widget.files));
    if (widget.handover case final WorkspaceMenuImportEnvelope menu) {
      _list!.take(menu);
    }
  }

  @override
  void dispose() {
    _list?.removeListener(_changed);
    _list?.dispose();
    _session?.endHandover();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _choose() async {
    final Result<List<PageFile>>? picked = await _session!.files?.pick(
      accept: const <String>['.json', 'image/*'],
      several: true,
    );
    if (!mounted || picked == null || !picked.ok) return;
    await _list!.add(picked.value ?? const <PageFile>[]);
  }

  Future<void> _import() async {
    final ImportEntry? all = _list!.replacement;
    if (all != null) {
      final bool replaces = await _session!.dialogs.ask(
        title: huiText('Replace this workspace?'),
        message: _loss(),
        confirmLabel: huiText('Replace'),
        destructive: true,
      );
      if (!replaces || !mounted) return;
    }
    final void Function() close = DialogScope.of(context).close;
    if (await _list!.run()) close();
  }

  String _loss() =>
      huiText('Replaces {what}. Cannot be undone.', <String, Object?>{
        'what': countsLine(
          documents: _session!.open!.workspace.docs.length,
          images: _session!.open!.images.images.length,
        ),
      });

  static const BoxStyle _pick = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    align: BoxAlign.center,
    justify: BoxAlign.center,
    columnGap: Length.px(12),
    rowGap: Length.px(8),
    minHeight: Length.px(64),
    padding: Insets.all(Length.px(8)),
    corners: BoxCorners.all(Length.px(4)),
  );
  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(12),
    minWidth: Length.zero,
  );

  @override
  Widget build(BuildContext context) {
    final ImportList list = _list!;
    final List<ImportEntry> entries = list.entries;
    final int count = list.count;
    final String label = huiPlural(
      'import.files',
      count,
      oneEnglish: 'Import {count} file',
      otherEnglish: 'Import {count} files',
    );
    final bool canRun = count > 0 && list.canWrite && !list.isBusy;
    return DialogBox(
      title: huiText('Import'),
      width: 680,
      closesBeside: entries.isEmpty,
      actions: <Widget>[
        Button.outline(
          label: huiText('Cancel'),
          size: ButtonSize.sm,
          onPressed: DialogScope.of(context).close,
        ),
        if (list.replacement == null)
          Button(
            label: count == 0 ? huiText('Import') : label,
            size: ButtonSize.sm,
            loading: list.isBusy,
            loadingLabel: huiText('Reading'),
            disabled: !canRun,
            onPressed: canRun ? () => unawaited(_import()) : null,
          )
        else
          Button.destructive(
            label: label,
            size: ButtonSize.sm,
            loading: list.isBusy,
            loadingLabel: huiText('Reading'),
            disabled: !canRun,
            onPressed: canRun ? () => unawaited(_import()) : null,
          ),
      ],
      child: StyledBox(
        styles: const <BoxStyle>[_column],
        children: <Widget>[
          StyledBox(
            styles: <BoxStyle>[
              _pick,
              BoxStyle(background: WorkColors.of(context).inset),
            ],
            children: <Widget>[
              if (PageWindow.of(context).hovers)
                QuietText(huiText('Drop files here or'), size: 13),
              Button.outline(
                label: huiText('Choose files'),
                icon: ArcaneIcon.folderOpen(size: IconSize.sm),
                size: ButtonSize.sm,
                onPressed: () => unawaited(_choose()),
              ),
            ],
          ),
          WorkText(
            id: ImportDialog.pasteId,
            label: huiText('Paste JSON'),
            placeholder: huiText('Paste JSON'),
            value: _pasted,
            maxLines: 5,
            code: true,
            onChanged: (String text) {
              _pasted = text;
              list.paste(text);
            },
          ),
          if (entries.isNotEmpty)
            DialogScroll(
              taken: 350,
              child: WorkList(
                label: huiText('Files'),
                words: KitWords.list,
                children: <Widget>[
                  for (final ImportEntry entry in entries) ..._rowsOf(entry),
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _rowsOf(ImportEntry entry) {
    final bool open = _unfolded.contains(entry.id);
    return <Widget>[
      _EntryRow(
        entry,
        busy: _list!.isBusy,
        loss:
            entry.choice == ImportChoice.replace &&
                entry.kind == ImportKind.workspace
            ? _loss()
            : null,
        showsProblems: open,
        onProblems: () => setState(
          () => open ? _unfolded.remove(entry.id) : _unfolded.add(entry.id),
        ),
        onChoice: (ImportChoice choice) => _list!.choose(entry, choice),
      ).row(context),
      if (open)
        for (final HuiIssue issue in entry.problems.take(50))
          WorkRow(
            name: issue.message,
            depth: 1,
            content: ProblemText(issue, path: true),
          ),
      if (entry.text != null &&
          widget.handover?.json == entry.text &&
          _session!.advanced)
        StyledBox(
          styles: const <BoxStyle>[
            BoxStyle(padding: Insets.symmetric(vertical: Length.px(4))),
          ],
          children: <Widget>[
            WorkCode(
              text: entry.text!,
              label: huiText('JSON'),
              maxLines: 14,
              readOnly: true,
              coloring: jsonColoring,
              words: KitWords.code,
              onChanged: (String _) {},
            ),
          ],
        ),
    ];
  }
}

/// A file, what it is, and what Import does with it.
final class _EntryRow {
  const _EntryRow(
    this.entry, {
    required this.busy,
    required this.loss,
    required this.showsProblems,
    required this.onProblems,
    required this.onChoice,
  });

  final ImportEntry entry;
  final bool busy;

  /// What replacing the workspace takes away.
  final String? loss;
  final bool showsProblems;
  final VoidCallback onProblems;
  final ValueChanged<ImportChoice> onChoice;

  Widget _icon() => switch (entry.kind) {
    ImportKind.document => entry.type!.railIcon(),
    ImportKind.workspace => ArcaneIcon.archive(size: IconSize.sm),
    ImportKind.catalog => ArcaneIcon.listOrdered(size: IconSize.sm),
    ImportKind.image => ArcaneIcon.image(size: IconSize.sm),
    ImportKind.reading => ArcaneIcon.file(size: IconSize.sm),
    ImportKind.nothing => ArcaneIcon.fileX(size: IconSize.sm),
  };

  String _word(ImportChoice choice) => switch ((entry.kind, choice)) {
    (_, ImportChoice.skip) => huiText('Skip'),
    (ImportKind.workspace, ImportChoice.add) => huiText('Add its documents'),
    (ImportKind.workspace, _) => huiText('Replace this workspace'),
    (ImportKind.catalog, _) => huiText('Use this catalog'),
    (ImportKind.image, _) => huiText('Add to Images'),
    (_, ImportChoice.add) => huiText('Add'),
    (_, ImportChoice.replace) => huiText('Replace {name}', <String, Object?>{
      'name': entry.replaces!.title,
    }),
  };

  WorkRow row(BuildContext context) {
    final String line = entry.kind == ImportKind.reading
        ? huiText('Reading')
        : entry.line;
    final ProblemCount problems = ProblemCount.of(entry.problems);
    return WorkRow(
      id: 'import-${entry.id}',
      name: <String>[
        entry.name,
        line,
        ?entry.failure,
      ].where((String part) => part.isNotEmpty).join(', '),
      leading: _icon(),
      tone: entry.failure == null ? WorkTone.neutral : WorkTone.problem,
      content: _EntryText(entry.name, line, failure: entry.failure, loss: loss),
      keepsTools: true,
      tools: <Widget>[
        if (problems.isNotEmpty)
          Button.ghost(
            label: problems.text,
            size: ButtonSize.sm,
            icon: showsProblems
                ? ArcaneIcon.chevronUp(size: IconSize.sm)
                : ArcaneIcon.chevronDown(size: IconSize.sm),
            onPressed: onProblems,
          ),
        if (entry.choices.length > 1)
          ArcaneDropdownMenu(
            trigger: Button.outline(
              label: _word(entry.choice),
              semanticLabel: '${entry.name}: ${_word(entry.choice)}',
              size: ButtonSize.sm,
              disabled: busy,
              icon: ArcaneIcon.chevronDown(size: IconSize.sm),
              iconPosition: ButtonIconPosition.trailing,
            ),
            items: <ArcaneMenuItem>[
              for (final ImportChoice choice in entry.choices)
                MenuItemAction(
                  label: _word(choice),
                  destructive:
                      entry.kind == ImportKind.workspace &&
                      choice == ImportChoice.replace,
                  onSelect: () => onChoice(choice),
                ),
            ],
          ),
      ],
    );
  }
}

class _EntryText extends StatelessWidget {
  const _EntryText(this.name, this.line, {this.failure, this.loss});

  final String name, line;
  final String? failure, loss;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
    padding: Insets.symmetric(vertical: Length.px(5)),
    wordBreaking: WordBreaking.anywhere,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    tag: BoxTag.span,
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      StyledBox.text(name),
      if (line.isNotEmpty) QuietText(line),
      if (failure case final String failure)
        QuietText(failure, tone: WorkTone.problem, status: true),
      if (loss case final String loss)
        QuietText(loss, tone: WorkTone.problem, status: true),
    ],
  );
}
