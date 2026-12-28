import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../commands/key_table.dart';
import '../frame/places.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/messages.dart';
import '../session/pane_layout.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'sample_popover.dart';
import 'stage_state.dart';

/// The bar of a stage: Sample and what the kind chooses, one line about the
/// picture, the tools of the kind, then the ones every stage has.
///
/// A tool that does not fit goes into the menu at the end, which also holds
/// the switches of the view. On a phone the line stands under the bar.
class StageBar extends StatelessWidget {
  const StageBar({
    required this.plays,
    this.switches = const <Widget>[],
    this.tools = const <WorkTool>[],
    this.view = const <ViewSwitch>[],
    this.viewItems = const <ArcaneMenuItem>[],
    this.camera,
    this.caption,
    this.note,
    this.onRetry,
    this.sample = true,
    super.key,
  });

  final List<Widget> switches;
  final List<WorkTool> tools;
  final List<ViewSwitch> view;
  final List<ArcaneMenuItem> viewItems;
  final StageCamera? camera;
  final String? caption;
  final StageNote? note;

  /// Loads the world again, beside the line that says that it failed.
  final Future<void> Function()? onRetry;
  final bool plays, sample;

  /// One press of Zoom in.
  static const double zoomStep = 1.25;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<(bool, bool, PaneLayout, double, bool)>(
      on: <Listenable>[session.playback, session.ui],
      pick: () => (
        session.playback.playing,
        session.ui.fullScreenBox == Places.stage,
        session.ui.panes,
        session.ui.viewport,
        session.playback.length != null,
      ),
      builder:
          (BuildContext context, (bool, bool, PaneLayout, double, bool) seen) =>
              _bar(
                context,
                playing: seen.$1,
                full: seen.$2,
                // The row under the picture has it then.
                plays: plays && !seen.$5,
              ),
    );
  }

  Widget _bar(
    BuildContext context, {
    required bool playing,
    required bool full,
    required bool plays,
  }) {
    final bool under =
        note == null &&
        caption != null &&
        EditorScope.of(context).ui.sideCovers;
    final String line = <String>[
      if (!under) ?caption,
      if (plays && !playing) huiText('Paused'),
    ].join('. ');
    final Widget bar = WorkBar.header(
      label: huiText('Stage'),
      start: <Widget>[if (sample) const SampleButton(), ...switches],
      middle: switch (note) {
        final StageNote note => Watch<String?>(
          on: <Listenable>[note],
          pick: () => note.text,
          builder: (BuildContext context, String? text) =>
              _Caption(text ?? line, onRetry: onRetry, speaks: note.speaks),
        ),
        null when line.isEmpty && (under || onRetry == null) => null,
        null => _Caption(line, onRetry: under ? null : onRetry),
      },
      // Half a word and an ellipsis say nothing, so a tool gives way before.
      middleMin: note?.room ?? (line.isEmpty ? 0 : 100),
      tools: WorkTools(<WorkTool>[
        ...tools,
        ..._common(context, playing: playing, full: full, plays: plays),
      ], more: huiText('More')),
    );
    if (!under) return bar;
    return StyledBox(
      styles: const <BoxStyle>[BoxStyle(shrink: 0, minWidth: Length.zero)],
      children: <Widget>[
        bar,
        _Caption(caption!, onRetry: onRetry, wraps: true),
      ],
    );
  }

  List<WorkTool> _common(
    BuildContext context, {
    required bool playing,
    required bool full,
    required bool plays,
  }) {
    final EditorSession session = EditorScope.of(context);
    final PageFullScreen screen = PageWindow.of(context).fullScreen;
    // On a phone two fingers zoom, and one of a pair would stay in the bar.
    final int zooms = session.ui.sideCovers ? -1 : 1;
    return <WorkTool>[
      if (plays)
        WorkTool(
          playing ? huiText('Pause') : huiText('Play'),
          icon: playing ? ArcaneIcon.pause : ArcaneIcon.play,
          shortcut: KeyTable.of('pause').key,
          onPressed: session.playback.toggle,
          startsGroup: true,
          priority: 3,
        ),
      if (camera case final StageCamera camera) ...<WorkTool>[
        WorkTool(
          huiText('Zoom out'),
          icon: ArcaneIcon.zoomOut,
          shortcut: KeyTable.of('zoom-out').key,
          onPressed: () => camera.zoomBy(1 / zoomStep),
          startsGroup: !plays,
          priority: zooms,
        ),
        WorkTool(
          huiText('Zoom in'),
          icon: ArcaneIcon.zoomIn,
          shortcut: KeyTable.of('zoom-in').key,
          onPressed: () => camera.zoomBy(zoomStep),
          priority: zooms,
        ),
        WorkTool(
          huiText('Reset view'),
          icon: ArcaneIcon.rotateCcw,
          shortcut: KeyTable.of('fit').key,
          onPressed: camera.reset,
          priority: 2,
        ),
      ],
      if (screen.isSupported)
        WorkTool(
          full ? huiText('Leave full screen') : huiText('Full screen'),
          icon: full ? ArcaneIcon.minimize : ArcaneIcon.maximize,
          onPressed: () => unawaited(
            full ? screen.leave() : _fillScreen(screen, session.messages),
          ),
          startsGroup: !plays && camera == null,
          priority: 2,
        ),
      if (view.isNotEmpty || viewItems.isNotEmpty)
        WorkTool(
          huiText('View'),
          icon: ArcaneIcon.settings2,
          priority: 4,
          menu: <ArcaneMenuItem>[
            for (final ViewSwitch each in view)
              MenuItemCheckbox(
                label: each.label,
                checked: each.value,
                shortcut: each.shortcut?.keys,
                onChanged: each.onChanged,
              ),
            if (view.isNotEmpty && viewItems.isNotEmpty)
              const MenuItemSeparator(),
            ...viewItems,
          ],
        ),
    ];
  }

  static Future<void> _fillScreen(
    PageFullScreen screen,
    Messages messages,
  ) async {
    if (await screen.enter(Places.stage)) return;
    messages.problem(
      huiText('The browser refused full screen.'),
      slot: 'full-screen',
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(
    this.text, {
    this.onRetry,
    this.speaks = true,
    this.wraps = false,
  });

  final String text;
  final bool speaks;
  final Future<void> Function()? onRetry;

  /// Whether it has a line of its own and takes as many as it needs.
  final bool wraps;

  static const BoxStyle _small = BoxStyle(
    minWidth: Length.zero,
    fontSize: Length.rem(.75),
  );
  static const BoxStyle _oneLine = BoxStyle(
    overflowX: BoxOverflow.hidden,
    whiteSpace: WhiteSpace.nowrap,
    ellipsis: true,
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      styles: <BoxStyle>[
        BoxStyle(
          display: BoxDisplay.flex,
          align: BoxAlign.center,
          columnGap: const Length.px(6),
          minWidth: Length.zero,
          padding: wraps
              ? const Insets.symmetric(
                  horizontal: Length.px(8),
                  vertical: Length.px(5),
                )
              : const Insets.symmetric(horizontal: Length.px(6)),
        ),
        if (wraps)
          BoxStyle(
            background: c.panel,
            border: BoxLines.only(bottom: BoxLine(1, c.divider)),
          ),
      ],
      children: <Widget>[
        StyledBox.text(
          text,
          title: wraps ? null : text,
          semantics: BoxSemantics(role: speaks ? BoxRole.status : null),
          styles: <BoxStyle>[
            _small,
            if (!wraps) _oneLine,
            BoxStyle(color: c.muted),
          ],
        ),
        if (onRetry case final Future<void> Function() retry)
          Button.ghost(
            label: huiText('Try again'),
            size: ButtonSize.sm,
            onPressed: () => unawaited(retry()),
          ),
      ],
    );
  }
}
