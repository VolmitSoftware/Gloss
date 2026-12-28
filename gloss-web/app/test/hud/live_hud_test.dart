/// What actions leave on the player's screen, and when it ends.
library;

import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/live_hud.dart';
import 'package:gloss_editor/stage/hud/parts/boss_bars.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/hud/stage_event.dart';
import 'package:test/test.dart';

StageEvent _event(Map<String, Object?> action) => StageEvent.ofAction(action)!;

void main() {
  late LiveHud hud;
  setUp(
    () => hud = LiveHud(
      (String text, {int color = 0xFFFFFF}) => HudLine.plain(text),
    ),
  );
  tearDown(() => hud.dispose());

  StageEvent bar(String id, double progress, {String priority = 'notice'}) =>
      _event(<String, Object?>{
        'type': 'bossbar',
        'id': id,
        'title': id,
        'progress': progress,
        'ticks': 100,
        'priority': priority,
      });

  test('a line of the chat gets older, and an earlier moment has none', () {
    hud
      ..answer(const MessageEvent('One'), 10)
      ..answer(const CommandEvent('spawn'), 30);
    expect(hud.chatAt(5), isEmpty);
    expect(hud.chatAt(20).single.age, 10);
    expect(
      <String>[for (final HudChatLine line in hud.chatAt(40)) line.text.plain],
      <String>['One', '/spawn'],
    );
    expect(hud.movesAt(229), isTrue);
    expect(hud.movesAt(30.0 + HudChat.ticks), isFalse);
  });

  test('the chat names a teleport and another server', () {
    hud
      ..answer(
        _event(<String, Object?>{
          'type': 'teleport',
          'world': 'minecraft:overworld',
          'x': 1,
          'y': 64,
          'z': -2.5,
          'yaw': 0,
          'pitch': 0,
        }),
        0,
      )
      ..answer(
        _event(<String, Object?>{'type': 'connect', 'server': 'lobby'}),
        0,
      );
    expect(
      <String>[for (final HudChatLine line in hud.chatAt(1)) line.text.plain],
      <String>['teleport minecraft:overworld 1 64 -2.5', 'connect lobby'],
    );
  });

  test('an open chat stays as it is when something is said', () {
    const HudState standing = HudState(
      chat: HudChat(
        <HudChatLine>[HudChatLine(HudLine.empty)],
        typed: HudTyped('/spa'),
        scroll: 2,
        tips: <Object, List<HudLine>>{'said-0': <HudLine>[]},
        suggestions: <String>['spawn'],
      ),
    );
    hud.answer(const MessageEvent('One'), 0);
    final HudChat chat = hud.over(standing, 1).chat!;
    expect(chat.lines, hasLength(2));
    expect(chat.typed, const HudTyped('/spa'));
    expect(chat.scroll, 2);
    expect(chat.tips, contains('said-0'));
    expect(chat.suggestions, <String>['spawn']);
  });

  test('the chat keeps a hundred lines', () {
    for (int i = 0; i < 103; i++) {
      hud.say(HudLine.plain('$i'), i.toDouble());
    }
    expect(hud.chatAt(200), hasLength(100));
    expect(hud.chatAt(200).first.text.plain, '3');
  });

  test('a title comes, stays and goes', () {
    hud.answer(
      _event(<String, Object?>{
        'type': 'title',
        'title': 'Hi',
        'fadeInTicks': 10,
        'stayTicks': 20,
        'fadeOutTicks': 10,
      }),
      100,
    );
    expect(hud.titleAt(99), isNull);
    expect(hud.titleAt(105)!.alpha, closeTo(.5, .02));
    expect(hud.titleAt(120)!.alpha, 1);
    expect(hud.titleAt(135)!.alpha, closeTo(.5, .02));
    expect(hud.titleAt(140), isNull);
  });

  test('a boss bar slides to its next value, and three share the screen', () {
    hud
      ..answer(bar('a', 0), 0)
      ..answer(bar('a', 1), 10);
    final HudBossBar moving = hud.bossBarsAt(11).single;
    expect(moving.goal, 1);
    expect(moving.progress, closeTo(.5, .01));
    expect(hud.bossBarsAt(12).single.progress, 1);
    expect(hud.bossBarsAt(110), isEmpty);
    for (final String id in <String>['b', 'c', 'd']) {
      hud.answer(bar(id, 1), 10);
    }
    expect(hud.over(const HudState(), 12).bossBars, hasLength(3));
  });

  test('the least important boss bar gives way, the oldest one last', () {
    hud
      ..answer(bar('low', 1, priority: 'ambient'), 0)
      ..answer(bar('b', 1), 0)
      ..answer(bar('c', 1), 1)
      ..answer(bar('high', 1, priority: 'modal'), 2);
    List<String> shown([HudState standing = const HudState()]) => <String>[
      for (final HudBossBar bar in hud.over(standing, 3).bossBars)
        bar.name.plain,
    ];
    expect(shown(), <String>['b', 'c', 'high']);
    expect(
      shown(
        HudState(
          bossBars: <HudBossBar>[
            HudBossBar(HudLine.plain('always'), 1, priority: 40),
          ],
        ),
      ),
      <String>['always', 'b', 'high'],
    );
  });

  test('a sound is named for two seconds', () {
    hud.answer(const SoundEvent('minecraft:block.bell.use'), 0);
    expect(hud.soundAt(39), 'minecraft:block.bell.use');
    expect(hud.soundAt(40), isNull);
  });

  test('nothing is left after clear', () {
    hud
      ..answer(const MessageEvent('One'), 0)
      ..answer(bar('a', 1), 0)
      ..clear();
    final HudState now = hud.over(const HudState(), 1);
    expect(now.chat, isNull);
    expect(now.bossBars, isEmpty);
    expect(hud.movesAt(1), isFalse);
  });
}
