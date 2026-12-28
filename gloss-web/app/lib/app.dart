import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import 'commands/key_handler.dart';
import 'frame/editor_frame.dart';
import 'frame/kit_words.dart';
import 'frame/overlays.dart';
import 'host/editor_host.dart';
import 'session/editor_scope.dart';
import 'session/editor_session.dart';
import 'session/watch.dart';
import 'state/notifier.dart';

/// The whole editor, the same on the page and in tests.
class EditorApp extends StatefulWidget {
  const EditorApp(this.host, {super.key});

  final EditorHost host;

  @override
  State<EditorApp> createState() => _EditorAppState();
}

class _EditorAppState extends State<EditorApp> {
  late final EditorSession _session = EditorSession(widget.host);
  late final KeyCommands _keys = KeyCommands(_session);

  @override
  void initState() => unawaited(_session.start());

  @override
  void dispose() => _session.dispose();

  @override
  Widget build(BuildContext context) => Watch<(ArcaneTheme, String, bool)>(
    on: <Listenable>[_session],
    pick: () => (_session.theme, _session.locale, _session.isRightToLeft),
    builder: (BuildContext context, (ArcaneTheme, String, bool) seen) {
      final (ArcaneTheme theme, String locale, bool rightToLeft) = seen;
      return WorkKeyNames(
        names: KitWords.keys,
        child: WorkPage(
          theme: theme,
          rightToLeft: rightToLeft,
          onKey: _keys.handle,
          overlays: <Widget>[
            // Another language draws everything again: the texts are read while
            // a widget is built, and one that did not change is not built.
            EditorScope(
              key: ValueKey<String>('over-$locale'),
              session: _session,
              child: const Overlays(),
            ),
            ArcaneSonner(
              manager: _session.toasts,
              offset: 38,
              dismissLabel: KitWords.closeOf,
            ),
            WorkQuestionDialog(_session.ui.questions),
          ],
          child: EditorScope(
            key: ValueKey<String>('page-$locale'),
            session: _session,
            child: const EditorFrame(),
          ),
        ),
      );
    },
  );
}
