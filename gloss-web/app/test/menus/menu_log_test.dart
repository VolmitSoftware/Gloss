/// The list of what the presses in Play ran.
library;

import 'package:gloss_editor/kinds/menu/menu_log.dart';
import 'package:gloss_editor/preview/action_log.dart';
import 'package:test/test.dart';

import 'menu_table.dart';
import 'menus_screen.dart' show button, menuOf;

LoggedAction _said(String text) => LoggedMessage(text);

void main() {
  late MenuTable table;
  late PlayLog log;

  setUp(() async {
    table = await MenuTable.open(<String, Map<String, Object?>>{
      'shop': menuOf(<Object?>[button('one', 0, 0)]),
    });
    table.draw();
    log = PlayLog();
  });

  void press() {
    table.press('one');
    log.pressed(table.pressed.last);
  }

  test('what runs at the tick of a press belongs to it', () {
    press();
    log
      ..ran(_said('a'), 0)
      ..ran(_said('b'), 0)
      ..ran(_said('c'), 20)
      ..ran(_said('d'), 20);
    final List<PlayLine> lines = log.lines;
    expect(lines, hasLength(2));
    expect((lines.first as PlayedPress).actions, hasLength(2));
    final PlayedLater later = lines.last as PlayedLater;
    expect(later.after, 20);
    expect(later.actions, hasLength(2));
  });

  test('a menu that opened again says so once, after a press', () {
    log.openedAgain();
    expect(log.lines, isEmpty);
    press();
    log
      ..openedAgain()
      ..openedAgain();
    expect(log.lines, hasLength(2));
    expect(log.lines.last, isA<OpenedAgain>());
  });

  test('it keeps the newest', () {
    for (int i = 0; i < PlayLog.capacity + 3; i++) {
      press();
    }
    expect(log.lines, hasLength(PlayLog.capacity));
    expect(log.dropped, 3);
    log.clear();
    expect(log.lines, isEmpty);
    expect(log.dropped, 0);
  });

  test('it tells once for what comes together, and not for nothing', () async {
    int told = 0;
    log.addListener(() => told++);
    press();
    log.ran(_said('a'), 0);
    expect(told, 0);
    await Future<void>.delayed(Duration.zero);
    expect(told, 1);
    log.follow(<String, Object>{'session.n': 1.0});
    await Future<void>.delayed(Duration.zero);
    expect(told, 2);
    log.follow(<String, Object>{'session.n': 1.0});
    await Future<void>.delayed(Duration.zero);
    expect(told, 2);
  });
}
