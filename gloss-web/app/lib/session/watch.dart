import 'package:arcane_ui/arcane_ui.dart';

import '../state/notifier.dart';
import 'editor_scope.dart';
import 'editor_session.dart';
import 'open_workspace.dart';

/// Builds again when [pick] answers something else, not on every change of
/// what it listens to.
///
/// [pick] runs often, so it only reads what is already worked out. It answers
/// a value with an equality of its own, usually a record of what [builder]
/// shows.
class Watch<T extends Object?> extends StatefulWidget {
  const Watch({
    required this.on,
    required this.pick,
    required this.builder,
    super.key,
  });

  final List<Listenable> on;
  final T Function() pick;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Watch<T>> createState() => _WatchState<T>();
}

class _WatchState<T extends Object?> extends State<Watch<T>> {
  late List<Listenable> _heard;
  late T _value;

  @override
  void initState() {
    _value = widget.pick();
    _listen(widget.on);
  }

  @override
  void didUpdateWidget(Watch<T> oldWidget) {
    _value = widget.pick();
    if (_same(_heard, widget.on)) return;
    _leave();
    _listen(widget.on);
  }

  @override
  void dispose() => _leave();

  void _listen(List<Listenable> sources) {
    _heard = List<Listenable>.of(sources, growable: false);
    for (final Listenable source in _heard) {
      source.addListener(_changed);
    }
  }

  void _leave() {
    for (final Listenable source in _heard) {
      source.removeListener(_changed);
    }
  }

  static bool _same(List<Listenable> a, List<Listenable> b) {
    if (a.length != b.length) return false;
    for (int index = 0; index < a.length; index++) {
      if (!identical(a[index], b[index])) return false;
    }
    return true;
  }

  void _changed() {
    if (!mounted) return;
    final T next = widget.pick();
    if (next == _value) return;
    setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

/// A [Watch] of the open workspace. It follows when another one is opened and
/// shows [closed] while there is none.
///
/// ```dart
/// WatchOpen<(String?, bool)>(
///   pick: (EditorSession session, OpenWorkspace open) =>
///       (open.workspace.activeId, session.advanced),
///   builder: (BuildContext context, OpenWorkspace open, (String?, bool) seen) => ...,
/// )
/// ```
///
/// It hears the session, its `ui`, the store of the document and the drafts,
/// and what [also] names.
class WatchOpen<T extends Object?> extends StatelessWidget {
  const WatchOpen({
    required this.pick,
    required this.builder,
    this.also,
    this.closed = const SizedBox.shrink(),
    super.key,
  });

  final T Function(EditorSession session, OpenWorkspace open) pick;
  final Widget Function(BuildContext context, OpenWorkspace open, T value)
  builder;
  final List<Listenable> Function(EditorSession session, OpenWorkspace open)?
  also;
  final Widget closed;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<OpenWorkspace?>(
      on: <Listenable>[session],
      pick: () => session.open,
      builder: (BuildContext context, OpenWorkspace? open) => open == null
          ? closed
          : Watch<T>(
              key: ValueKey<OpenWorkspace>(open),
              on: <Listenable>[
                session,
                session.ui,
                open.store,
                open.drafts,
                ...?also?.call(session, open),
              ],
              pick: () => pick(session, open),
              builder: (BuildContext context, T value) =>
                  builder(context, open, value),
            ),
    );
  }
}
