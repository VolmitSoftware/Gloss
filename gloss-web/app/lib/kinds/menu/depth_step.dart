import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData;

import '../../commands/arrange.dart';
import '../../config/editing.dart';
import '../../l10n/words.dart';
import '../../logic/multi_select.dart';

/// What changes which component lies in front of which.
enum DepthStep {
  forward(Words('Bring forward'), ArcaneIcon.arrowUp),
  backward(Words('Send backward'), ArcaneIcon.arrowDown),
  toFront(Words('Bring to front'), ArcaneIcon.bringToFront),
  toBack(Words('Send to back'), ArcaneIcon.sendToBack),
  nearer(Words('Nearer'), ArcaneIcon.chevronUp),
  deeper(Words('Deeper'), ArcaneIcon.chevronDown);

  const DepthStep(this.label, this.icon);

  final Words label;
  final IconData icon;

  /// Changes the selected components.
  void run(Arrange arrange) => switch (this) {
    DepthStep.forward => arrange.restack(HuiZOrder.forward),
    DepthStep.backward => arrange.restack(HuiZOrder.backward),
    DepthStep.toFront => arrange.restack(HuiZOrder.toFront),
    DepthStep.toBack => arrange.restack(HuiZOrder.toBack),
    DepthStep.nearer => arrange.shiftDepth(-huiDepthStep),
    DepthStep.deeper => arrange.shiftDepth(huiDepthStep),
  };
}
