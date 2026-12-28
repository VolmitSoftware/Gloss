import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/command.dart';
import '../l10n/hui_localizations.dart';
import '../services/storage_service.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'dialog_parts.dart';
import 'tour_steps.dart';

/// Remembers in this browser that the tour was closed.
const String tourSeenKey = 'gloss.tour.v1';

/// The guided tour. It shows while `session.ui.tourOpen` is set, and starts by
/// itself with the first document of the browser workspace. Under a dialog it
/// waits.
class TourLayer extends StatefulWidget {
  const TourLayer({super.key});

  @override
  State<TourLayer> createState() => _TourLayerState();
}

class _TourLayerState extends State<TourLayer> {
  late final EditorSession _session = EditorScope.of(context);
  int _step = 0;

  /// Whether this visit is done with starting it.
  bool _started = false;

  @override
  void initState() {
    _session.addListener(_start);
    // Nothing else may change while the page is built.
    PageWindow.of(context).afterBuild(_start);
  }

  @override
  void dispose() => _session.removeListener(_start);

  void _start() {
    if (_started || !mounted || _session.place != Place.editor) return;
    if (_session.open case final open?
        when !open.isServer && open.workspace.active != null) {
      _started = true;
      if (StorageService.read(tourSeenKey) == null) _session.ui.tourOpen = true;
    }
  }

  void _go(int step) => setState(() => _step = step);

  void _close() {
    _step = 0;
    StorageService.write(tourSeenKey, 'seen');
    _session.ui.tourOpen = false;
    final PageWindow window = PageWindow.of(context);
    window.afterBuild(() {
      // The card had the focus and is gone.
      if (window.hasFocus) return;
      for (final String id in tourSteps.last.targets(_session)) {
        if (window.areaOf(id) != null) return window.focus(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Watch<bool>(
    on: <Listenable>[_session, _session.ui],
    pick: () =>
        _session.ui.tourOpen &&
        !_session.ui.covered &&
        _session.place == Place.editor,
    builder: (BuildContext context, bool shown) => shown
        ? _Tour(step: _step, onStep: _go, onClose: _close)
        : const SizedBox.shrink(),
  );
}

class _Tour extends StatefulWidget {
  const _Tour({
    required this.step,
    required this.onStep,
    required this.onClose,
  });

  final int step;
  final ValueChanged<int> onStep;
  final VoidCallback onClose;

  @override
  State<_Tour> createState() => _TourState();
}

/// Shades the page around the target with four boxes, so the target itself
/// can still be used.
class _TourState extends State<_Tour> {
  static const String _card = 'tour', _next = 'tour-next', _text = 'tour-text';

  late final PageWindow _window = PageWindow.of(context);
  late final List<VoidCallback> _ends;

  BoxArea? _target;
  double _width = 0, _height = 0;

  /// The height of the card, known once it is drawn.
  double _cardHeight = 190;

  @override
  void initState() {
    _measure();
    _ends = <VoidCallback>[
      // Columns slide and notices push the page down, so sizes are not enough.
      _window.everyFrame((Duration _) => _follow()),
      _window.onKey(_key),
    ];
    _window.afterBuild(() {
      if (mounted) _window.focus(_next, scrolls: false);
    });
  }

  @override
  void didUpdateWidget(_Tour oldWidget) {
    _measure();
    // The first step has no Back that could keep the focus.
    if (oldWidget.step == widget.step) return;
    _window.afterBuild(() {
      if (mounted && !_window.hasFocus) _window.focus(_next, scrolls: false);
    });
  }

  @override
  void dispose() {
    for (final VoidCallback end in _ends) {
      end();
    }
  }

  bool _key(KeyPress press) {
    if (press.key != BoxKey.escape) return false;
    widget.onClose();
    return true;
  }

  void _follow() {
    if (mounted && _measure()) setState(() {});
  }

  /// Whether anything has moved.
  bool _measure() {
    final double width = _window.width, height = _window.height;
    BoxArea? found;
    for (final String id in tourSteps[widget.step].targets(
      EditorScope.of(context),
    )) {
      found = TourPlace.around(_window.areaOf(id), width, height);
      if (found != null) break;
    }
    final double card = _window.areaOf(_card)?.height ?? _cardHeight;
    if (_same(found, _target) &&
        width == _width &&
        height == _height &&
        card == _cardHeight) {
      return false;
    }
    _target = found;
    _width = width;
    _height = height;
    _cardHeight = card;
    return true;
  }

  static bool _same(BoxArea? one, BoxArea? other) =>
      one?.left == other?.left &&
      one?.top == other?.top &&
      one?.width == other?.width &&
      one?.height == other?.height;

  static const BoxStyle _fixed = BoxStyle(
    position: BoxPosition.fixed,
    // Over the drawers, under what a dialog or a menu opens.
    layer: 50,
  );
  static const BoxStyle _column = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(8),
    padding: Insets.all(Length.px(12)),
    corners: BoxCorners.all(Length.px(6)),
  );
  static const BoxStyle _topLine = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    justify: BoxAlign.spaceBetween,
    columnGap: Length.px(8),
    minHeight: Length.px(28),
  );
  static const BoxStyle _buttons = BoxStyle(
    display: BoxDisplay.flex,
    justify: BoxAlign.end,
    columnGap: Length.px(8),
    margin: Insets.only(top: Length.px(4)),
  );

  Widget _shade(Color color, BoxArea area) => StyledBox(
    semantics: BoxSemantics.decoration,
    onTap: widget.onClose,
    styles: <BoxStyle>[
      _fixed,
      BoxStyle(
        left: Length.px(area.left),
        top: Length.px(area.top),
        width: Length.px(area.width),
        height: Length.px(area.height),
        background: color,
      ),
    ],
  );

  List<Widget> _around(WorkColors c, BoxArea? hole) => <Widget>[
    for (final BoxArea area
        in hole == null
            ? <BoxArea>[BoxArea(0, 0, _width, _height)]
            : <BoxArea>[
                BoxArea(0, 0, _width, hole.top),
                BoxArea(0, hole.bottom, _width, _height - hole.bottom),
                BoxArea(0, hole.top, hole.left, hole.height),
                BoxArea(hole.right, hole.top, _width - hole.right, hole.height),
              ])
      if (area.width > 0 && area.height > 0) _shade(c.shade, area),
    if (hole != null)
      StyledBox(
        semantics: BoxSemantics.decoration,
        styles: <BoxStyle>[
          _fixed,
          BoxStyle(
            left: Length.px(hole.left),
            top: Length.px(hole.top),
            width: Length.px(hole.width),
            height: Length.px(hole.height),
            corners: const BoxCorners.all(Length.px(4)),
            border: BoxLines.all(BoxLine(2, c.ring)),
            catchesPointer: false,
          ),
        ],
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final int step = widget.step;
    final TourStep shown = tourSteps[step];
    final bool last = step == tourSteps.length - 1;
    final BoxArea place = TourPlace.card(_target, _width, _height, _cardHeight);
    final Command? command = switch (shown.command) {
      final String id when _window.hovers => EditorScope.of(
        context,
      ).commands.find(id),
      _ => null,
    };
    return Collection(
      gap: 0,
      children: <Widget>[
        // First, because the number of boxes around the target changes, and a
        // card that moves in the page loses the focus.
        StyledBox(
          id: _card,
          semantics: BoxSemantics(
            role: BoxRole.dialog,
            label: huiText('Guided tour'),
            describedBy: _text,
          ),
          styles: <BoxStyle>[
            _fixed,
            _column,
            BoxStyle(
              layer: 51,
              left: Length.px(place.left),
              top: Length.px(place.top),
              width: Length.px(place.width),
              color: c.ink,
              background: c.panel,
              border: BoxLines.all(BoxLine(1, c.border)),
            ),
          ],
          children: <Widget>[
            StyledBox(
              styles: const <BoxStyle>[_topLine],
              children: <Widget>[
                QuietText(
                  huiText('Step {value} of {length}', <String, Object?>{
                    'value': step + 1,
                    'length': tourSteps.length,
                  }),
                ),
                IconButton(
                  icon: ArcaneIcon.x(size: IconSize.sm),
                  size: ButtonSize.iconSm,
                  tooltip: huiText('Close'),
                  onPressed: widget.onClose,
                ),
              ],
            ),
            StyledBox(
              id: _text,
              // The focus stays on Next, so the new step is read out.
              semantics: const BoxSemantics(role: BoxRole.status),
              styles: const <BoxStyle>[
                BoxStyle(
                  display: BoxDisplay.flex,
                  direction: FlexDirection.column,
                  rowGap: Length.px(4),
                ),
              ],
              children: <Widget>[
                StyledBox.text(
                  shown.title(),
                  tag: BoxTag.h2,
                  styles: const <BoxStyle>[BoxStyle(weight: 600)],
                ),
                StyledBox.text(shown.body()),
              ],
            ),
            if (command?.shortcut case final shortcut?)
              WorkKeys(shortcut.key.words(context)),
            StyledBox(
              styles: const <BoxStyle>[_buttons],
              children: <Widget>[
                if (step > 0)
                  Button.outline(
                    key: const ValueKey<String>('back'),
                    label: huiText('Back'),
                    size: ButtonSize.sm,
                    onPressed: () => widget.onStep(step - 1),
                  ),
                Button(
                  key: const ValueKey<String>('next'),
                  id: _next,
                  label: last ? huiText('Done') : huiText('Next'),
                  size: ButtonSize.sm,
                  onPressed: last
                      ? widget.onClose
                      : () => widget.onStep(step + 1),
                ),
              ],
            ),
          ],
        ),
        ..._around(c, _target),
      ],
    );
  }
}
