import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';

/// The room for a list or a text that scrolls inside a dialog, as high with
/// one row as with many.
class DialogRoom extends StatelessWidget {
  const DialogRoom({
    required this.height,
    required this.child,
    this.taken = 150,
    super.key,
  });

  /// In pixels, less in a low window.
  final double height;

  /// What the title, the buttons and the rest take of the screen of a phone.
  final double taken;
  final Widget child;

  static final Map<(double, double), BoxStyle> _known =
      <(double, double), BoxStyle>{};

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      _known[(height, taken)] ??= BoxStyle(
        display: BoxDisplay.flex,
        direction: FlexDirection.column,
        minWidth: Length.zero,
        minHeight: const Length.px(120),
        shrink: 0,
        height: Length.min(<Length>[
          Length.px(height),
          Length.sum(<Length>[const Length.dvh(100), Length.px(-taken - 90)]),
        ]),
        on: <BoxOn>[
          BoxOn(
            const BoxWhen.atMost(ArcaneDialog.phoneWidth),
            BoxStyle(
              height: Length.sum(<Length>[
                const Length.dvh(100),
                Length.px(-taken),
              ]),
            ),
          ),
        ],
      ),
    ],
    children: <Widget>[child],
  );
}

/// A part of a dialog that is as high as what stands in it, and scrolls once
/// the title and the buttons would leave the window.
class DialogScroll extends StatelessWidget {
  const DialogScroll({required this.child, this.taken = 100, super.key});

  /// What the title, the buttons and the rest take, in pixels.
  final double taken;
  final Widget child;

  static final Map<double, BoxStyle> _known = <double, BoxStyle>{};

  static Length _rest(double taken) => Length.max(<Length>[
    const Length.px(120),
    Length.sum(<Length>[const Length.dvh(100), Length.px(-taken)]),
  ]);

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[
      _known[taken] ??= BoxStyle(
        minWidth: Length.zero,
        overflowY: BoxOverflow.auto,
        maxHeight: _rest(taken),
      ),
    ],
    children: <Widget>[child],
  );
}

/// Tabs over a line, for a place that is no bar.
class TabLine extends StatelessWidget {
  const TabLine({required this.child, this.inset = 0, super.key});

  final Widget child;

  /// Before the first tab, in pixels.
  final double inset;

  static final Map<(Object, double), BoxStyle> _known =
      <(Object, double), BoxStyle>{};

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      styles: <BoxStyle>[
        _known[(c.divider, inset)] ??= BoxStyle(
          shrink: 0,
          minWidth: Length.zero,
          padding: Insets.symmetric(horizontal: Length.px(inset)),
          border: BoxLines.only(bottom: BoxLine(1, c.divider)),
        ),
      ],
      children: <Widget>[child],
    );
  }
}

/// The pages of a dialog, one of them shown under their tabs.
class DialogPages<T extends Object> extends StatelessWidget {
  const DialogPages({
    required this.id,
    required this.label,
    required this.pages,
    required this.selected,
    required this.onSelected,
    required this.child,
    super.key,
  });

  final String id;

  /// What the tabs are called for a screen reader.
  final String label;
  final Map<T, String> pages;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget child;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minWidth: Length.zero,
    minHeight: Length.zero,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      TabLine(
        child: WorkTabs<T>(
          id: id,
          label: label,
          height: 32,
          selected: selected,
          onSelected: onSelected,
          tabs: <WorkTab<T>>[
            for (final MapEntry<T, String> page in pages.entries)
              WorkTab<T>(page.key, page.value),
          ],
        ),
      ),
      WorkTabPanel(tabs: id, label: pages[selected]!, child: child),
    ],
  );
}

/// A line of controls: a field that takes the room, and buttons.
class DialogLine extends StatelessWidget {
  const DialogLine({required this.children, this.wraps = false, super.key});

  final List<Widget> children;
  final bool wraps;

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    rowGap: Length.px(8),
    minWidth: Length.zero,
    shrink: 0,
  );
  static const BoxStyle _wraps = BoxStyle(wrap: true);

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: <BoxStyle>[_line, if (wraps) _wraps],
    children: children,
  );
}

/// The one field of a small dialog under its label, with what is wrong with
/// the text, or else a [note].
///
/// The [control] takes [describedBy] of the same id for its sentence.
class DialogField extends StatelessWidget {
  const DialogField({
    required this.id,
    required this.label,
    required this.control,
    this.problem,
    this.note,
    super.key,
  });

  /// The id of the control.
  final String id;
  final String label;
  final Widget control;
  final String? problem, note;

  static String describedBy(String id) => '$id-note';

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(4),
    minWidth: Length.zero,
    wordBreaking: WordBreaking.anywhere,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      StyledBox(
        tag: BoxTag.label,
        labelFor: id,
        children: <Widget>[StyledBox.text(label)],
      ),
      control,
      // It keeps its line, so the buttons under it stay where they are.
      StyledBox(
        id: describedBy(id),
        styles: const <BoxStyle>[BoxStyle(minHeight: Length.px(18))],
        children: <Widget>[
          if (problem ?? note case final String text)
            QuietText(
              text,
              tone: problem == null ? WorkTone.neutral : WorkTone.problem,
              status: true,
            ),
        ],
      ),
    ],
  );
}

/// Muted words beside a title or under a row.
class QuietText extends StatelessWidget {
  const QuietText(
    this.text, {
    this.tone = WorkTone.neutral,
    this.status = false,
    this.size = 12,
    this.reading,
    super.key,
  });

  final String text;
  final WorkTone tone;
  final BoxReading? reading;

  /// Whether a change of it is read out.
  final bool status;
  final double size;

  @override
  Widget build(BuildContext context) => StyledBox.text(
    text,
    reading: reading,
    semantics: status
        ? const BoxSemantics(role: BoxRole.status)
        : const BoxSemantics(),
    styles: <BoxStyle>[
      BoxStyle(
        color: tone == WorkTone.neutral
            ? WorkColors.of(context).muted
            : WorkColors.of(context).inkOf(tone),
        fontSize: Length.rem(size / 16),
      ),
    ],
  );
}

/// Copies one value, such as a path or a command.
class CopyButton extends StatelessWidget {
  const CopyButton(this.text, {required this.name, super.key});

  final String text;

  /// What is copied, for the name of the button.
  final String name;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: ArcaneIcon.copy(size: IconSize.sm),
    size: ButtonSize.iconSm,
    tooltip: huiText('Copy {name}', <String, Object?>{'name': name}),
    onPressed: () =>
        EditorScope.of(context).copy(text, done: huiText('Copied')),
  );
}
