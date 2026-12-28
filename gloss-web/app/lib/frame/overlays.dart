import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../dialogs/tour.dart';
import '../l10n/hui_localizations.dart';
import '../search/search_palette.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'dialogs.dart';

/// What lies over the frame: the dialogs, Search, the tour, and what takes the
/// files that are dragged over the page.
class Overlays extends StatelessWidget {
  const Overlays({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorUi ui = EditorScope.of(context).ui;
    return Collection(
      // Nothing here stands in the page, and gaps would make it longer than
      // the window.
      gap: 0,
      children: <Widget>[
        const DialogLayer(),
        Watch<bool>(
          on: <Listenable>[ui],
          pick: () => ui.searchOpen,
          builder: (BuildContext context, bool open) => open
              ? DialogScope(
                  close: () => ui.searchOpen = false,
                  child: const SearchPalette(),
                )
              : const SizedBox.shrink(),
        ),
        const TourLayer(),
        const _Drop(),
      ],
    );
  }
}

/// Takes files that are dropped on the page.
class _Drop extends StatelessWidget {
  const _Drop();

  static bool _takesFiles(EditorSession session) => switch (session.place) {
    Place.editor => !(session.open?.readOnly ?? true),
    Place.start => true,
    Place.waiting || Place.failed || Place.pair || Place.opening => false,
  };

  static void _open(EditorSession session, List<PageFile> files) {
    void import() => session.dialogs.import(files: files);
    session.place == Place.editor ? import() : session.openLocalAnd(import);
  }

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<bool>(
      on: <Listenable>[session],
      pick: () => _takesFiles(session),
      builder: (BuildContext context, bool takes) => WorkDrop(
        label: huiText('Drop documents or PNG images'),
        onFiles: takes ? (List<PageFile> files) => _open(session, files) : null,
      ),
    );
  }
}
