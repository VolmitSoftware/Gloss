import 'package:arcane_ui/arcane_ui.dart';

import '../hud_mark.dart';
import '../hud_view.dart';
import '../parts/chat.dart' show HudTyped;
import '../parts/window.dart';
import 'screen_run.dart';

/// Something that an action put in front of the player and that waits for him.
abstract class OpenScreen {
  OpenScreen(this.run, {this.ticks}) : _since = run.now;

  final ScreenRun run;

  /// How long the server waits, or null for as long as it takes.
  final int? ticks;
  final double _since;

  bool get late => ticks != null && run.now >= _since + ticks!;

  /// Null for a question in chat.
  HudWindow? get window;

  /// What stands in the open chat.
  HudTyped? get typed => null;

  void press(HudPress press);
  void drag(HudPress press) {}
  void scroll(HudPress press, double way) {}
  bool key(KeyPress press) => false;

  /// The fields over the picture.
  List<Widget> over(HudSheet sheet, double gui) => const <Widget>[];

  /// Escape.
  void leave();

  /// The time of the server is over.
  void expire();
}
