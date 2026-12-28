import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../doctype/unread_reason.dart';
import '../l10n/hui_localizations.dart';
import '../property/json_path.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../state/editor_store.dart';

/// Takes the place of a stage or of settings while the file cannot be read.
/// Its text is in Code.
class UnreadFile extends StatelessWidget {
  const UnreadFile(this.unread, {super.key});

  final UnreadReason unread;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WorkEmpty.failed(
      title: huiText('This file cannot be read'),
      reason: unread.message,
      actions: <Widget>[
        if (session.open?.store case final EditorStore store
            when store.view != EditorView.code)
          Button.outline(
            label: huiText('Open Code'),
            size: ButtonSize.sm,
            onPressed: () =>
                session.showInCode(JsonPath.ofIssue(unread.path, store.json)),
          ),
      ],
    );
  }
}
