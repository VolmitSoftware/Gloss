import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../problems/problems_panel.dart';
import '../server/pair_page.dart';
import '../server/start_page.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/pane_layout.dart';
import '../session/watch.dart';
import '../stage/playback.dart';
import '../state/notifier.dart';
import 'dock.dart';
import 'document_body.dart';
import 'document_header.dart';
import 'footer.dart';
import 'notice_strip.dart';
import 'places.dart';
import 'side_column.dart';
import 'start_failure.dart';
import 'toolbar.dart';

/// The frame of the page. It is the same one for every place, so the toolbar
/// and the footer stay where they are when a workspace opens.
class EditorFrame extends StatefulWidget {
  const EditorFrame({super.key});

  @override
  State<EditorFrame> createState() => _EditorFrameState();
}

class _EditorFrameState extends State<EditorFrame> {
  EditorSession? _session;
  FrameSource? _frames;
  final List<VoidCallback> _ends = <VoidCallback>[];

  @override
  void dispose() {
    for (final VoidCallback end in _ends) {
      end();
    }
    // Another language puts a new frame in the place of this one before it
    // leaves, and that one has brought its own.
    final Playback? playback = _session?.playback;
    if (playback != null && identical(playback.frames, _frames)) {
      playback.frames = null;
    }
  }

  /// Gives the session what only the page has.
  void _enter(
    EditorSession session,
    PageWindow window,
    PlatformServices services,
  ) {
    if (_session != null) return;
    _session = session;
    final FrameSource frames = _frames = (void Function() onFrame) =>
        window.everyFrame((Duration _) => onFrame());
    session
      ..window = window
      ..services = services
      ..ui.viewport = window.width
      ..playback.frames = frames;
    _ends
      ..add(window.onResize(() => session.ui.viewport = window.width))
      ..add(
        window.fullScreen.follow(
          () => session.ui.fullScreenBox = window.fullScreen.box,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    _enter(session, PageWindow.of(context), context.services);
    return Watch<OpenWorkspace?>(
      on: <Listenable>[session],
      pick: () => session.open,
      builder: (BuildContext context, OpenWorkspace? open) => Watch<_Shape>(
        on: <Listenable>[session, session.ui, ?open?.store],
        pick: () => _shapeOf(session),
        builder: (BuildContext context, _Shape shape) => _frame(session, shape),
      ),
    );
  }

  static _Shape _shapeOf(EditorSession session) {
    final EditorUi ui = session.ui;
    final PaneLayout panes = ui.panes;
    final double viewport = ui.viewport;
    return (
      place: session.place,
      side: (
        width: panes.sideWidth,
        max: panes.roomFor(Pane.side, viewport: viewport),
        open: panes.sideOpen,
        drawer: ui.sideDrawer && ui.sideCovers,
      ),
      dock: !session.hasDock || ui.sideCovers
          ? null
          : (
              width: panes.dockWidth,
              max: panes.roomFor(Pane.dock, viewport: viewport),
              open: panes.dockOpen,
              drawer: ui.dockDrawer && ui.dockCovers,
            ),
    );
  }

  Widget _frame(EditorSession session, _Shape shape) {
    final EditorUi ui = session.ui;
    final bool working = switch (shape.place) {
      Place.opening || Place.editor => true,
      Place.waiting || Place.failed || Place.start || Place.pair => false,
    };
    final _PaneShape side = shape.side;
    final _PaneShape? dock = shape.dock;
    return WorkFrame(
      toolbar: const Toolbar(),
      progress: working ? const PublishLine() : null,
      notice: const NoticeStrip(),
      side: !working
          ? null
          : WorkPane(
              label: huiText('Lists'),
              width: side.width > side.max ? side.max : side.width,
              min: Pane.side.min,
              max: side.max,
              open: side.open,
              drawer: side.drawer,
              onDrawer: (bool open) => ui.sideDrawer = open,
              opener: Toolbar.sideButton,
              onResized: (double width) => ui.resizePane(Pane.side, width),
              child: const PaneFocus(Places.side, child: SideColumn()),
            ),
      dock: !working || dock == null
          ? null
          : WorkPane(
              label: huiText('Panel'),
              width: dock.width > dock.max ? dock.max : dock.width,
              min: Pane.dock.min,
              max: dock.max,
              coversBelow: PaneLayout.dockCoversBelow,
              open: dock.open,
              drawer: dock.drawer,
              onDrawer: (bool open) => ui.dockDrawer = open,
              opener: DocumentHeader.dockButton,
              onResized: (double width) => ui.resizePane(Pane.dock, width),
              child: const PaneFocus(Places.dock, child: Dock()),
            ),
      content: WorkFade(
        show: shape.place,
        fills: true,
        child: switch (shape.place) {
          Place.waiting => WorkLoading(huiText('Loading')),
          Place.failed => const StartFailure(),
          Place.start => const StartPage(),
          Place.pair => PairPage(
            code: session.pairCode,
            serverId: session.pairServerId,
          ),
          Place.opening => WorkLoading(
            huiText('Loading {name}', <String, Object?>{
              'name': session.openingName,
            }),
          ),
          Place.editor => const _Work(),
        },
      ),
      footer: const Footer(),
    );
  }
}

typedef _PaneShape = ({double width, double max, bool open, bool drawer});
typedef _Shape = ({Place place, _PaneShape side, _PaneShape? dock});

/// Remembers that the pane [id] had the focus last, for the keys that go to
/// the next pane.
class PaneFocus extends StatelessWidget {
  const PaneFocus(
    this.id, {
    required this.child,
    this.named = false,
    super.key,
  });

  final String id;

  /// Whether this box is the pane and has its [id]. The columns have one from
  /// the kit already.
  final bool named;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return StyledBox(
      id: named ? id : null,
      tabIndex: named ? -1 : null,
      onFocus: (bool inside) {
        if (inside) session.focusedPane = id;
      },
      styles: const <BoxStyle>[column],
      children: <Widget>[child],
    );
  }
}

/// The document with the problems under it.
class _Work extends StatelessWidget {
  const _Work();

  @override
  Widget build(BuildContext context) {
    final EditorUi ui = EditorScope.of(context).ui;
    return StyledBox(
      styles: const <BoxStyle>[column],
      children: <Widget>[
        const PaneFocus(Places.middle, named: true, child: DocumentBody()),
        Watch<(bool, bool)>(
          on: <Listenable>[ui],
          pick: () => (ui.problemsOpen, ui.sideCovers),
          builder: (BuildContext context, (bool, bool) seen) {
            final (bool open, bool sheet) = seen;
            if (sheet) {
              return _ProblemsSheet(
                closeLabel: huiText('Close'),
                isOpen: open,
                onClose: () => ui.problemsOpen = false,
                child: const StyledBox(
                  styles: <BoxStyle>[column, _sheet],
                  children: <Widget>[ProblemsPanel()],
                ),
              );
            }
            return _Problems(open: open);
          },
        ),
      ],
    );
  }

  static const BoxStyle _sheet = BoxStyle(height: Length.dvh(60));
}

/// The kit reads the title of a sheet to a screen reader and draws it too. The
/// tabs of the panel say it already.
class _ProblemsSheet extends ArcaneSheet {
  const _ProblemsSheet({
    required super.isOpen,
    required super.child,
    super.onClose,
    super.closeLabel,
  }) : super.bottom();

  @override
  String get defaultLabel => huiText('Problems');
}

/// The panel under the document, as high as its edge was moved. It slides in
/// and out.
class _Problems extends StatefulWidget {
  const _Problems({required this.open});

  final bool open;

  @override
  State<_Problems> createState() => _ProblemsState();
}

class _ProblemsState extends State<_Problems> {
  double? _height;

  /// Runs while a closed panel is still on its way out.
  Timer? _leaves;

  @override
  void didUpdateWidget(_Problems oldWidget) {
    if (widget.open == oldWidget.open) return;
    _leaves?.cancel();
    _leaves = widget.open
        ? null
        : Timer(WorkMotion.calm, () => setState(() => _leaves = null));
    final EditorSession session = EditorScope.of(context);
    if (!widget.open && session.focusedPane == Places.problems) {
      session.focus(Places.middle);
    }
  }

  @override
  void dispose() {
    _leaves?.cancel();
    super.dispose();
  }

  static const BoxStyle _in = BoxStyle(
    overflowY: BoxOverflow.clip,
    animation: BoxAnimation(
      <BoxFrame>[BoxFrame(0, BoxStyle(height: Length.zero))],
      duration: WorkMotion.calm,
      curve: WorkMotion.curve,
    ),
    on: <BoxOn>[
      BoxOn(BoxWhen.reducedMotion, BoxStyle(animation: BoxAnimation.none)),
    ],
  );
  static const BoxStyle _out = BoxStyle(
    overflowY: BoxOverflow.clip,
    animation: BoxAnimation(
      <BoxFrame>[BoxFrame(1, BoxStyle(height: Length.zero))],
      duration: WorkMotion.calm,
      curve: WorkMotion.curve,
      holdsEnd: true,
    ),
    on: <BoxOn>[
      BoxOn(
        BoxWhen.reducedMotion,
        BoxStyle(animation: BoxAnimation.none, height: Length.zero),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.open && _leaves == null) return const SizedBox.shrink();
    final EditorUi ui = EditorScope.of(context).ui;
    final double height = _height ?? ui.panes.problemsHeight;
    final BoxStyle size = BoxStyle(
      height: Length.px(height),
      maxHeight: const Length.dvh(60),
    );
    return StyledBox(
      styles: const <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          direction: FlexDirection.column,
          shrink: 0,
          minWidth: Length.zero,
        ),
      ],
      children: <Widget>[
        WorkSplitter(
          label: huiText('Problems'),
          size: height,
          min: Pane.problems.min,
          max: Pane.problems.max,
          rows: true,
          trailing: true,
          onChanged: (double value) => setState(() => _height = value),
          onSettled: (double value) => ui.resizePane(Pane.problems, value),
          onReset: () {
            setState(() => _height = Pane.problems.fallback);
            ui.resizePane(Pane.problems, Pane.problems.fallback);
          },
        ),
        StyledBox(
          inert: !widget.open,
          styles: <BoxStyle>[size, widget.open ? _in : _out],
          children: <Widget>[
            StyledBox(
              styles: <BoxStyle>[
                const BoxStyle(
                  display: BoxDisplay.flex,
                  direction: FlexDirection.column,
                ),
                size,
              ],
              children: const <Widget>[
                PaneFocus(Places.problems, named: true, child: ProblemsPanel()),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
