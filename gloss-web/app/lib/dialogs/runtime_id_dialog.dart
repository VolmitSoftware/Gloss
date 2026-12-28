import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../config/defaults.dart' show sanitizeMenuId;
import '../doctype/doctype.dart';
import '../frame/dialog_box.dart';
import '../frame/dialogs.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/rename_effects.dart';
import '../state/editor_store.dart' show StoreNames;
import '../state/workspace.dart';
import 'dialog_parts.dart';
import 'store_answers.dart';

/// Changes the id that a server knows a document by, and with it the name of
/// its file. What leads to a menu follows.
class RuntimeIdDialog extends StatefulWidget {
  const RuntimeIdDialog({required this.documentId, super.key});

  final String documentId;

  @override
  State<RuntimeIdDialog> createState() => _RuntimeIdDialogState();
}

class _RuntimeIdDialogState extends State<RuntimeIdDialog> {
  String? _text;
  String? _refused;

  static const String _field = 'runtime-id-field';

  final CaretControl _caret = CaretControl();

  @override
  void initState() {
    // Typing replaces the old id, as in every field for a name.
    _caret.select(0, caret: _document?.runtimeId?.length ?? 0);
  }

  WorkspaceDoc? get _document =>
      EditorScope.of(context).open?.workspace.byId(widget.documentId);

  /// Why [id] cannot be the id of [document], or null.
  static String? _refusal(
    Workspace workspace,
    WorkspaceDoc document,
    String typed,
    String id,
  ) {
    if (typed.trim().isEmpty || id.isEmpty) return huiText('Needs an id');
    final bool taken = workspace.docs.any(
      (WorkspaceDoc other) =>
          other.id != document.id &&
          other.kind == document.kind &&
          other.runtimeId?.toLowerCase() == id.toLowerCase(),
    );
    return taken
        ? huiText('A {document} already uses "{id}".', <String, Object?>{
            'document': DocumentTypeRegistry.of(document.kind).noun,
            'id': id,
          })
        : null;
  }

  void _change(EditorSession session, OpenWorkspace open, String next) {
    final WorkspaceDoc document = open.workspace.byId(widget.documentId)!;
    final String before = document.runtimeId!;
    final String? effects = renameEffects(
      open.workspace,
      document,
      next,
    ).effects;
    final ({bool result, String? problem}) answer = answered(
      open.store,
      () => open.store.renameDocumentRuntimeId(document.id, next),
    );
    if (!answer.result) {
      setState(() => _refused = answer.problem ?? huiText('Cannot be read'));
      return;
    }
    DialogScope.of(context).close();
    session.messages.undo(
      effects == null
          ? huiText('Renamed {previous} to {next}', <String, Object?>{
              'previous': before,
              'next': next,
            })
          : huiText(
              'Renamed {previous} to {next}. Also changed: {effects}',
              <String, Object?>{
                'previous': before,
                'next': next,
                'effects': effects,
              },
            ),
      () => answered(
        open.store,
        () => open.store.renameDocumentRuntimeId(document.id, before),
      ),
      slot: 'document',
    );
  }

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final OpenWorkspace? open = session.open;
    final WorkspaceDoc? document = _document;
    final String? current = document?.runtimeId;
    if (open == null || document == null || current == null) {
      return const SizedBox.shrink();
    }
    final String typed = _text ?? current;
    final String next = sanitizeMenuId(typed);
    final bool same = next == current;
    final String? refusal = same && typed.trim().isNotEmpty
        ? null
        : _refusal(open.workspace, document, typed, next);
    final ({String? effects, String? problem}) follows = same || refusal != null
        ? (effects: null, problem: null)
        : renameEffects(open.workspace, document, next);
    final String? problem = _refused ?? refusal ?? follows.problem;
    final bool ready = !same && problem == null;
    final String? path = DocumentTypeRegistry.of(document.kind).dataPath(next);
    return DialogBox(
      title: huiText('Change runtime id'),
      width: 460,
      actions: <Widget>[
        Button.outline(
          label: huiText('Cancel'),
          onPressed: DialogScope.of(context).close,
        ),
        Button(
          label: huiText('Change'),
          disabled: !ready,
          onPressed: () => _change(session, open, next),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: <Widget>[
          DialogField(
            id: _field,
            label: huiText('Runtime id'),
            problem: problem,
            note: path,
            control: WorkText(
              id: _field,
              control: _caret,
              value: typed,
              label: huiText('Runtime id'),
              code: true,
              autofocus: true,
              semantics: BoxSemantics(
                invalid: problem != null,
                describedBy: DialogField.describedBy(_field),
              ),
              onChanged: (String text) => setState(() {
                _text = text;
                _refused = null;
              }),
              onSubmitted: (String _) {
                if (ready) _change(session, open, next);
              },
            ),
          ),
          if (follows.effects case final String effects)
            QuietText(
              huiText('Also changes: {effects}', <String, Object?>{
                'effects': effects,
              }),
              status: true,
            ),
        ],
      ),
    );
  }
}
