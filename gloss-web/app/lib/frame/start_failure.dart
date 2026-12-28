import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';

/// The editor could not read what it needs to start. The saved workspace can
/// still be taken out, as it is in the browser.
class StartFailure extends StatelessWidget {
  const StartFailure({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WorkEmpty.failed(
      title: huiText('The editor could not start.'),
      reason: session.failure,
      actions: <Widget>[
        Button(
          label: huiText('Try again'),
          size: ButtonSize.sm,
          onPressed: () => unawaited(session.start()),
        ),
        Button.outline(
          label: huiText('Export the saved workspace'),
          size: ButtonSize.sm,
          onPressed: () => unawaited(_export(session)),
        ),
      ],
    );
  }

  static Future<void> _export(EditorSession session) async {
    String? stored;
    try {
      stored = await session.storedWorkspace();
    } on Object catch (error) {
      session.messages.problem('$error');
      return;
    }
    if (stored == null) {
      session.messages.note(huiText('No workspace is saved in this browser.'));
      return;
    }
    await session.saveFile('gloss-workspace.json', utf8.encode(stored));
  }
}
