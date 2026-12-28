import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/attention.dart';
import '../attention/saved_state.dart';
import '../commands/key_table.dart';
import '../config/build_info.dart';
import '../config/links.dart';
import '../l10n/hui_localizations.dart';
import '../mcp/program_access.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../stage/stage_reading.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'code_letters.dart';

/// The line of state under everything.
class Footer extends StatelessWidget {
  const Footer({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<bool>(
      on: <Listenable>[session],
      pick: () =>
          session.place == Place.editor || session.place == Place.opening,
      builder: (BuildContext context, bool working) => working
          ? const WorkBar.footer(
              start: <Widget>[_Saved()],
              middle: _File(),
              end: <Widget>[
                WorkOnly.wide(child: _Zoom()),
                WorkOnly.wide(child: _Build()),
                _Connection(),
                _Problems(),
                WorkOnly.wide(child: _Keys()),
                ProgramAccess(),
              ],
            )
          : WorkBar.footer(
              start: const <Widget>[_Build(always: true)],
              end: <Widget>[
                for (final HuiLink link in huiLinks.take(3))
                  FooterButton(huiText(link.label), href: link.url),
              ],
            ),
    );
  }
}

/// A word of the footer that can be pressed.
class FooterButton extends StatelessWidget {
  const FooterButton(
    this.text, {
    this.mark,
    this.tone = WorkTone.neutral,
    this.onPressed,
    this.href,
    this.label,
    this.id,
    super.key,
  });

  final String text;
  final Widget? mark;
  final WorkTone tone;
  final VoidCallback? onPressed;
  final String? href;

  /// More than [text] for a screen reader.
  final String? label;
  final String? id;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(5),
    height: Length.px(24),
    padding: Insets.symmetric(horizontal: Length.px(5)),
    corners: BoxCorners.all(Length.px(3)),
    decoration: TextDecoration.none,
    whiteSpace: WhiteSpace.nowrap,
    cursor: BoxCursor.pointer,
    tabularFigures: true,
    on: <BoxOn>[BoxOn(BoxWhen.coarsePointer, BoxStyle(height: Length.px(40)))],
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      id: id,
      tag: href == null ? BoxTag.button : BoxTag.a,
      href: href,
      newTab: href != null,
      onTap: onPressed,
      semantics: BoxSemantics(label: label),
      styles: <BoxStyle>[
        _box,
        BoxStyle(
          color: tone == WorkTone.neutral ? c.muted : c.inkOf(tone),
          on: <BoxOn>[
            BoxOn(BoxWhen.hovered, BoxStyle(background: c.hover, color: c.ink)),
          ],
        ),
      ],
      children: <Widget>[?mark, StyledBox.text(text)],
    );
  }
}

const BoxStyle _figures = BoxStyle(
  tabularFigures: true,
  whiteSpace: WhiteSpace.nowrap,
);

/// The path of the open file, and where the pointer is on the stage.
class _File extends StatelessWidget {
  const _File();

  static const BoxStyle _path = BoxStyle(
    minWidth: Length.zero,
    overflowX: BoxOverflow.hidden,
    whiteSpace: WhiteSpace.nowrap,
    ellipsis: true,
  );

  @override
  Widget build(BuildContext context) => WorkOnly.wide(
    child: WatchOpen<String>(
      pick: (EditorSession session, OpenWorkspace open) {
        final WorkspaceDoc? document = session.showsDocument
            ? open.workspace.active
            : null;
        return document == null
            ? ''
            : session.documents.pathOf(document) ?? document.title;
      },
      builder: (BuildContext context, OpenWorkspace _, String path) =>
          StyledBox(
            styles: const <BoxStyle>[
              BoxStyle(
                display: BoxDisplay.flex,
                align: BoxAlign.center,
                columnGap: Length.px(12),
                minWidth: Length.zero,
              ),
            ],
            children: <Widget>[
              StyledBox.text(
                path,
                styles: <BoxStyle>[_path, codeLetters(context)],
              ),
              const _Pointer(),
            ],
          ),
    ),
  );
}

class _Pointer extends StatelessWidget {
  const _Pointer();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final StageReading reading = session.reading;
    return Watch<String>(
      on: <Listenable>[reading, session],
      pick: () {
        final double? x = reading.pointerX, y = reading.pointerY;
        return !session.advanced || x == null || y == null
            ? ''
            : 'x ${x.toStringAsFixed(2)} y ${y.toStringAsFixed(2)}';
      },
      builder: (BuildContext context, String text) => text.isEmpty
          ? const SizedBox.shrink()
          : StyledBox.text(
              text,
              reading: BoxReading.leftToRight,
              styles: const <BoxStyle>[_figures],
            ),
    );
  }
}

class _Zoom extends StatelessWidget {
  const _Zoom();

  @override
  Widget build(BuildContext context) {
    final StageReading reading = EditorScope.of(context).reading;
    return Watch<int?>(
      on: <Listenable>[reading],
      pick: () => switch (reading.zoom) {
        final double zoom => (zoom * 100).round(),
        null => null,
      },
      builder: (BuildContext context, int? percent) => percent == null
          ? const SizedBox.shrink()
          : StyledBox.text('$percent%', styles: const <BoxStyle>[_figures]),
    );
  }
}

class _Saved extends StatelessWidget {
  const _Saved();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<SavedState?>(
      on: <Listenable>[session.attention, session],
      pick: () => session.open == null ? null : session.attention.saved,
      builder: (BuildContext context, SavedState? saved) {
        if (saved == null) return const SizedBox.shrink();
        final WorkColors c = WorkColors.of(context);
        return StyledBox.text(
          saved.text,
          semantics: const BoxSemantics(role: BoxRole.status),
          styles: <BoxStyle>[
            _figures,
            if (saved.tone != WorkTone.neutral)
              BoxStyle(color: c.inkOf(saved.tone)),
          ],
        );
      },
    );
  }
}

class _Build extends StatelessWidget {
  const _Build({this.always = false});

  /// Shows it in Simple as well, without the commit.
  final bool always;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<bool>(
      on: <Listenable>[session],
      pick: () => session.advanced,
      builder: (BuildContext context, bool advanced) {
        final String text = <String>[
          if (huiBuildVersion.isNotEmpty) huiBuildVersion,
          if (advanced) huiBuildCommit,
        ].join(' ');
        return text.isEmpty || !advanced && !always
            ? const SizedBox.shrink()
            : StyledBox.text(
                text,
                reading: BoxReading.leftToRight,
                styles: const <BoxStyle>[_figures],
              );
      },
    );
  }
}

class _Connection extends StatelessWidget {
  const _Connection();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<(String, WorkTone)?>(
      on: <Listenable>[session.attention],
      pick: () => session.attention.connection,
      builder: (BuildContext context, (String, WorkTone)? word) => word == null
          ? const SizedBox.shrink()
          : FooterButton(
              word.$1,
              mark: WorkMark(word.$1, tone: word.$2),
              label: '${huiText('Servers')}: ${word.$1}',
              onPressed: session.attention.showServer,
            ),
    );
  }
}

class _Problems extends StatelessWidget {
  const _Problems();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<(ProblemCount, bool)?>(
      on: <Listenable>[session.attention, session],
      pick: () => session.open == null
          ? null
          : (session.attention.problems, session.attention.checking),
      builder: (BuildContext context, (ProblemCount, bool)? found) =>
          switch (found) {
            null => const SizedBox.shrink(),
            (final ProblemCount count, final bool checking) => FooterButton(
              !checking
                  ? count.text
                  : count.isEmpty
                  ? huiText('Checking')
                  : huiText('{problems}, checking', <String, Object?>{
                      'problems': count.text,
                    }),
              id: 'problems-button',
              tone: count.tone,
              onPressed: () => session.commands.run('help.problems'),
            ),
          },
    );
  }
}

class _Keys extends StatelessWidget {
  const _Keys();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    if (!PageWindow.of(context).hovers) return const SizedBox.shrink();
    return ArcaneTooltip(
      text:
          '${huiText('Keyboard shortcuts')} '
          '(${KeyTable.of('shortcuts').key.text(context)})',
      child: StyledBox(
        tag: BoxTag.button,
        onTap: session.dialogs.shortcuts,
        semantics: BoxSemantics(label: huiText('Keyboard shortcuts')),
        styles: <BoxStyle>[
          FooterButton._box,
          BoxStyle(color: WorkColors.of(context).muted),
        ],
        children: <Widget>[ArcaneIcon.keyboard(size: IconSize.sm)],
      ),
    );
  }
}
