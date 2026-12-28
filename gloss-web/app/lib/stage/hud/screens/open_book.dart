import 'package:arcane_ui/arcane_ui.dart';

import '../hud_text.dart';
import '../hud_view.dart';
import '../parts/book.dart';
import '../parts/window.dart';
import 'open_screen.dart';

final class OpenBook extends OpenScreen {
  OpenBook(super.run, List<String> pages)
    : _pages = <HudLine>[
        for (final String page in pages) run.read(page, color: HudBook.ink),
      ];

  final List<HudLine> _pages;
  int _page = 0;

  @override
  HudWindow get window =>
      HudBook(_pages[_page], page: _page, pages: _pages.length);

  void _turn(int way) {
    final int next = (_page + way).clamp(0, _pages.length - 1);
    if (next == _page) return;
    _page = next;
    run.changed();
  }

  @override
  void press(HudPress press) {
    switch (press.id) {
      case HudBook.next:
        _turn(1);
      case HudBook.back:
        _turn(-1);
      case HudBook.done:
        run.close();
    }
  }

  @override
  bool key(KeyPress press) {
    switch (press.key) {
      case BoxKey.pageDown:
        _turn(1);
      case BoxKey.pageUp:
        _turn(-1);
      default:
        return false;
    }
    return true;
  }

  @override
  void leave() => run.close();
  @override
  void expire() {}
}
