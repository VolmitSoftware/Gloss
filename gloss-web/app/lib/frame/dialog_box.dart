import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import 'dialogs.dart';
import 'kit_words.dart';

/// The box of every dialog: its title and close button on top, the content,
/// and the buttons at the end.
///
/// ```dart
/// DialogBox(
///   title: huiText('Export'),
///   width: 680,
///   actions: <Widget>[Button(label: huiText('Download'), onPressed: ...)],
///   child: ...,
/// )
/// ```
///
/// Escape, the close button and a press beside it close it; what has text in
/// it that would be lost sets [closesBeside] to false. On a phone it takes the
/// whole screen, except for an [alert].
class DialogBox extends StatelessWidget {
  const DialogBox({
    required this.title,
    required this.child,
    this.actions = const <Widget>[],
    this.width = 560,
    this.id,
    this.alert = false,
    this.closesBeside = true,
    this.nearTop = false,
    super.key,
  });

  final String title;
  final Widget child;

  /// From the harmless one to the one that does what the title says.
  final List<Widget> actions;

  /// In pixels, less in a narrow window.
  final double width;
  final String? id;

  /// Asks for an answer: it has no close button, and a press beside it does
  /// nothing.
  final bool alert;
  final bool closesBeside;

  /// Keeps its upper edge in one place while its content grows and shrinks.
  final bool nearTop;

  static const BoxStyle _content = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(12),
    minWidth: Length.zero,
  );

  /// On a phone the buttons of a dialog reach from side to side.
  static const double _aboveButtons = 72;

  static bool _fills(BuildContext context) =>
      PageWindow.of(context).width <= ArcaneDialog.phoneWidth;

  @override
  Widget build(BuildContext context) => ArcaneDialog(
    id: id,
    isOpen: true,
    title: title,
    maxWidth: width,
    fillsPhone: !alert,
    nearTop: nearTop,
    alert: alert,
    showCloseButton: false,
    showTitleCloseButton: !alert,
    closeLabel: huiText('Close'),
    barrierDismissible: !alert && closesBeside,
    onClose: DialogScope.of(context).close,
    actions: actions.isEmpty ? null : actions,
    child: StyledBox(
      styles: const <BoxStyle>[BoxStyle(minWidth: Length.zero)],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_content],
          children: <Widget>[child],
        ),
        // The ones of the page lie under the dialog, out of reach.
        ArcaneSonner(
          manager: EditorScope.of(context).toasts,
          offset: _fills(context) ? 12 : 38,
          edgeOffset: _fills(context) ? _aboveButtons : 38,
          dismissLabel: KitWords.closeOf,
        ),
      ],
    ),
  );
}
