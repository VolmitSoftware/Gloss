import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/connection_words.dart' show countsLine;
import '../config/links.dart' show huiImageFolder, huiPluginFolder;
import '../frame/dialog_box.dart';
import '../frame/kit_words.dart';
import '../l10n/hui_localizations.dart';
import '../library/row_parts.dart' show Fills;
import '../logic/image_paths.dart';
import '../logic/validation.dart' show HuiIssue, HuiSeverity;
import '../server/server_parts.dart';
import '../session/document_actions.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import '../state/workspace_bundle.dart';
import 'dialog_parts.dart';
import 'image_use.dart';

enum _Export { document, workspace }

/// Gets a file out: the open document, or everything.
class ExportDialog extends StatefulWidget {
  const ExportDialog({this.whole = false, super.key});

  /// Starts with the whole workspace, not with the open document.
  final bool whole;

  static const String workspaceFile = 'gloss-workspace.json';

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  static const String _tabs = 'export-pages';

  late _Export _of = widget.whole ? _Export.workspace : _Export.document;
  bool _packs = false;

  static String _nameOf(_Export of) => switch (of) {
    _Export.document => huiText('This document'),
    _Export.workspace => huiText('Whole workspace'),
  };

  Future<void> _saveImages(EditorSession session, OpenWorkspace open) async {
    setState(() => _packs = true);
    await saveImages(session, open.images);
    if (mounted) setState(() => _packs = false);
  }

  Future<void> _saveWorkspace(EditorSession session, OpenWorkspace open) async {
    open.store.flushAutosave();
    final bool saved = await session.saveFile(
      ExportDialog.workspaceFile,
      utf8.encode(encodeWorkspaceBundle(open.workspace, open.images)),
    );
    if (!saved) return;
    session.messages.done(
      huiText('Saved {fileName}', const <String, Object?>{
        'fileName': ExportDialog.workspaceFile,
      }),
      slot: 'file',
    );
  }

  /// A server can change what is shown while the dialog is open.
  @override
  Widget build(BuildContext context) => WatchOpen<(int, int, int)>(
    also: (EditorSession _, OpenWorkspace open) => <Listenable>[
      open.workspace,
      open.images,
    ],
    pick: (EditorSession _, OpenWorkspace open) => (
      open.store.documentRevision,
      open.workspace.contentRevision,
      open.images.revision,
    ),
    builder: (BuildContext context, OpenWorkspace open, (int, int, int) _) =>
        _dialog(EditorScope.of(context), open),
  );

  Widget _dialog(EditorSession session, OpenWorkspace open) {
    final WorkspaceDoc? active = open.workspace.active;
    final WorkspaceDoc? document =
        active != null && session.documents.canTransfer(active) ? active : null;
    final _Export of = document == null ? _Export.workspace : _of;
    final Set<String> images = document == null
        ? const <String>{}
        : imagesIn(session.documents.jsonOf(document));
    return DialogBox(
      title: huiText('Export'),
      width: 680,
      actions: switch (of) {
        _Export.document => <Widget>[
          Button.outline(
            label: huiText('Copy'),
            icon: ArcaneIcon.copy(size: IconSize.sm),
            size: ButtonSize.sm,
            onPressed: () => unawaited(session.documents.copyJson()),
          ),
          if (images.isNotEmpty)
            Button.outline(
              label: 'images.zip',
              icon: ArcaneIcon.fileArchive(size: IconSize.sm),
              size: ButtonSize.sm,
              loading: _packs,
              loadingLabel: huiText('Loading'),
              disabled: open.images.images.isEmpty,
              onPressed: () => unawaited(_saveImages(session, open)),
            ),
          Button(
            label: huiText('Download'),
            icon: ArcaneIcon.download(size: IconSize.sm),
            size: ButtonSize.sm,
            onPressed: () => unawaited(session.documents.download()),
          ),
        ],
        _Export.workspace => <Widget>[
          Button(
            label: huiText('Download'),
            icon: ArcaneIcon.download(size: IconSize.sm),
            size: ButtonSize.sm,
            onPressed: () => unawaited(_saveWorkspace(session, open)),
          ),
        ],
      },
      child: DialogRoom(
        height: 460,
        child: DialogPages<_Export>(
          id: _tabs,
          label: huiText('Export'),
          selected: of,
          onSelected: (_Export of) => setState(() => _of = of),
          pages: <_Export, String>{
            for (final _Export of in _Export.values)
              if (of == _Export.workspace || document != null) of: _nameOf(of),
          },
          child: of == _Export.document
              ? _DocumentFile(session, open, document!, images)
              : _WorkspaceFile(open),
        ),
      ),
    );
  }
}

class _DocumentFile extends StatelessWidget {
  const _DocumentFile(this.session, this.open, this.document, this.images);

  final EditorSession session;
  final OpenWorkspace open;
  final WorkspaceDoc document;

  /// What the document names of the pictures.
  final Set<String> images;

  @override
  Widget build(BuildContext context) {
    final DocumentActions documents = session.documents;
    final int errors = open.store.issues
        .where((HuiIssue issue) => issue.severity == HuiSeverity.error)
        .length;
    final int missing = images
        .where((String path) => !open.images.contains(path))
        .length;
    return StyledBox(
      styles: const <BoxStyle>[_page],
      children: <Widget>[
        if (errors > 0)
          _Warning(
            huiPlural(
              'export.errors',
              errors,
              oneEnglish: 'Gloss may refuse to load this file: {count} error.',
              otherEnglish:
                  'Gloss may refuse to load this file: {count} errors.',
            ),
            tone: WorkTone.problem,
            action: Button.outline(
              label: huiText('Show problems'),
              size: ButtonSize.sm,
              onPressed: () {
                session.ui
                  ..closeAll()
                  ..problemsOpen = true;
              },
            ),
          ),
        if (missing > 0)
          _Warning(
            huiPlural(
              'export.missing_in_browser',
              missing,
              oneEnglish: '{count} image is not in this browser, so images.zip leaves it out.',
              otherEnglish: '{count} images are not in this browser, so images.zip leaves them out.',
            ),
            tone: WorkTone.warning,
          ),
        WorkProperties(
          children: <Widget>[
            WorkProperty(
              label: huiText('File'),
              control: CodeText(documents.fileNameOf(document)),
            ),
            if (documents.pathOf(document) case final String path)
              copyRow(huiText('On the server'), '$huiPluginFolder$path'),
            if (images.isNotEmpty) copyRow(huiText('Images'), huiImageFolder),
          ],
        ),
        Fills(
          child: WorkCode(
            id: 'export-json',
            label: huiText('JSON'),
            text: documents.jsonOf(document),
            readOnly: true,
            coloring: jsonColoring,
            words: KitWords.code,
            onChanged: (String _) {},
          ),
        ),
      ],
    );
  }

  static const BoxStyle _page = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(8),
    padding: Insets.only(top: Length.px(8)),
    minHeight: Length.zero,
    minWidth: Length.zero,
    grow: 1,
  );
}

class _WorkspaceFile extends StatelessWidget {
  const _WorkspaceFile(this.open);

  final OpenWorkspace open;

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[BoxStyle(padding: Insets.only(top: Length.px(8)))],
    children: <Widget>[
      WorkProperties(
        children: <Widget>[
          WorkProperty(
            label: huiText('Workspace'),
            control: StyledBox.text(open.name),
          ),
          WorkProperty(
            label: huiText('Contents'),
            control: StyledBox.text(
              countsLine(
                documents: open.workspace.docs.length,
                images: open.images.images.length,
              ),
            ),
          ),
          WorkProperty(
            label: huiText('Size'),
            control: StyledBox.text(
              huiFormatBytes(
                open.workspace.estimateBytes() +
                    open.images.estimateUsageBytes(),
              ),
              reading: BoxReading.ofText,
            ),
          ),
          WorkProperty(
            label: huiText('File'),
            control: const CodeText(ExportDialog.workspaceFile),
          ),
        ],
      ),
    ],
  );
}

class _Warning extends StatelessWidget {
  const _Warning(this.text, {required this.tone, this.action});

  final String text;
  final WorkTone tone;
  final Widget? action;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    align: BoxAlign.center,
    justify: BoxAlign.spaceBetween,
    columnGap: Length.px(12),
    rowGap: Length.px(4),
    padding: Insets.symmetric(horizontal: Length.px(8), vertical: Length.px(6)),
    corners: BoxCorners.all(Length.px(4)),
    shrink: 0,
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      styles: <BoxStyle>[
        _box,
        BoxStyle(background: c.groundOf(tone), color: c.inkOf(tone)),
      ],
      children: <Widget>[StyledBox.text(text), ?action],
    );
  }
}
