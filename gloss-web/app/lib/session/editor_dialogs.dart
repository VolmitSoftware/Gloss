import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:arcane_ui/workbench.dart' show WorkAnswer, WorkQuestion;

import '../dialogs/dialogs.dart';
import '../dialogs/import_list.dart';
import '../l10n/hui_localizations.dart';
import '../library/versions_dialog.dart';
import '../services/image_library.dart';
import '../state/workspace.dart';
import '../state/workspace_route.dart';
import 'editor_session.dart';
import 'editor_ui.dart';

/// Every dialog of the editor, opened by name.
///
/// ```dart
/// session.dialogs.newDocument(kind: DocumentTypes.menu.kind);
/// if (await session.dialogs.ask(title: ..., confirmLabel: ...)) ...
/// ```
final class EditorDialogs {
  const EditorDialogs(this._session);

  final EditorSession _session;

  EditorUi get _ui => _session.ui;

  /// Beside the open document unless [folderId] or [atRoot] says otherwise.
  void newDocument({
    WorkspaceDocKind? kind,
    String? folderId,
    bool atRoot = false,
  }) => _ui.open(
    EditorDialog(
      'new-document',
      (void Function() _) => NewDocumentDialog(
        kind: kind,
        folderId:
            folderId ??
            (atRoot ? null : _session.open?.workspace.active?.folderId),
      ),
    ),
  );

  /// Files that were dropped or picked, or a menu that a server handed over.
  /// While Import is open they join its list.
  void import({
    List<PageFile> files = const <PageFile>[],
    WorkspaceMenuImportEnvelope? handover,
  }) {
    final ImportList? shown = ImportList.of(_session);
    if (shown != null) {
      unawaited(shown.add(files));
      if (handover != null) shown.take(handover);
      return;
    }
    _ui.open(
      EditorDialog(
        'import',
        (void Function() _) => ImportDialog(files: files, handover: handover),
      ),
    );
  }

  void export({bool whole = false}) => _ui.open(
    EditorDialog('export', (void Function() _) => ExportDialog(whole: whole)),
  );

  /// With [onUse] the dialog is a picker and closes after the choice.
  void images({
    void Function(List<StoredImage> images)? onUse,
    bool several = false,
  }) => _ui.open(
    EditorDialog(
      'images',
      (void Function() _) => ImagesDialog(onUse: onUse, several: several),
    ),
  );

  /// With [server] its group is open and in sight.
  void settings([SettingsPage page = SettingsPage.servers, String? server]) =>
      _ui.open(
        EditorDialog(
          'settings',
          (void Function() _) => SettingsDialog(page: page, server: server),
        ),
      );

  void versions(String documentId) => _ui.open(
    EditorDialog(
      'versions',
      (void Function() _) => VersionsDialog(documentId: documentId),
    ),
  );

  void help() =>
      _ui.open(EditorDialog('help', (void Function() _) => const HelpDialog()));

  /// `?` opens the list and closes it again.
  void shortcuts() => _ui.dialog?.id == 'shortcuts'
      ? _ui.close('shortcuts')
      : _ui.open(
          EditorDialog(
            'shortcuts',
            (void Function() _) => const ShortcutsDialog(),
          ),
        );

  void runtimeId(String documentId) => _ui.open(
    EditorDialog(
      'runtime-id',
      (void Function() _) => RuntimeIdDialog(documentId: documentId),
    ),
  );

  /// Paste a code and pair, without leaving the open workspace.
  void pair() =>
      _ui.open(EditorDialog('pair', (void Function() _) => const PairDialog()));

  void move(List<String> documentIds) => _ui.open(
    EditorDialog(
      'move',
      (void Function() _) => MoveDialog(documentIds: documentIds),
    ),
  );

  /// Asks before something that Undo cannot take back. [title] names the
  /// thing and [confirmLabel] the verb. False when it was left in any way,
  /// also by [other], which does [onOther] instead.
  Future<bool> ask({
    required String title,
    required String confirmLabel,
    String? message,
    bool destructive = false,
    String? other,
    void Function()? onOther,
  }) async {
    final WorkAnswer answer = await _ui.questions.ask(
      WorkQuestion(
        title,
        text: message,
        main: confirmLabel,
        other: other,
        cancel: huiText('Cancel'),
        destructive: destructive,
      ),
    );
    if (answer == WorkAnswer.other) onOther?.call();
    return answer == WorkAnswer.main;
  }
}
