import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../session/editor_session.dart';

/// Several figures or words of code in their own order inside of a sentence,
/// also in a language that is read from right to left. A box of its own has
/// [StyledBox.reading] for this.
String inOwnOrder(BuildContext context, String text) =>
    WorkReading.isRightToLeft(context) ? '\u2066$text\u2069' : text;

/// The side column stands at the right and the dock at the left there.
IconData sideColumnIcon(EditorSession session) =>
    session.isRightToLeft ? ArcaneIcon.panelRight : ArcaneIcon.panelLeft;

IconData dockIcon(EditorSession session) =>
    session.isRightToLeft ? ArcaneIcon.panelLeft : ArcaneIcon.panelRight;

/// The side from which the page is read, for words over a stage, where left
/// stays left.
BoxReading pageReading(BuildContext context) =>
    WorkReading.isRightToLeft(context)
    ? BoxReading.rightToLeft
    : BoxReading.leftToRight;

/// Leads to what was there before.
IconData backIcon(BuildContext context) => WorkReading.isRightToLeft(context)
    ? ArcaneIcon.arrowRight
    : ArcaneIcon.arrowLeft;

/// Opens what lies behind.
IconData onwardIcon(BuildContext context) => WorkReading.isRightToLeft(context)
    ? ArcaneIcon.chevronLeft
    : ArcaneIcon.chevronRight;
