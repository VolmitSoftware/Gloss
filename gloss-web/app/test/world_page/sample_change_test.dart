import 'package:gloss_editor/logic/gloss_show.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/world/sample_change.dart';
import 'package:test/test.dart';

void main() {
  void repairs(String condition, String words, {String permission = ''}) =>
      test(condition, () {
        final Sample sample = Sample();
        final SampleChange? change = SampleChange.towards(
          <Object?>[condition],
          sample,
          permission: permission,
        );
        expect(change?.words, words);
        change!.apply(sample);
        expect(glossShowMatches(condition, scope: sample.condition()), isTrue);
        expect(permission.isEmpty || sample.hasPermission(permission), isTrue);
      });

  repairs("hasPermission('viewer', 'vip.join')", 'Permission vip.join');
  repairs("inGroup('viewer', 'staff')", 'Group staff');
  repairs("!inGroup('viewer', 'default')", 'Without default');
  repairs('viewer.health < 5', 'Health 4');
  repairs('viewer.healthPercent <= 25', 'Health 5');
  repairs('30 <= viewer.level', 'Level 30');
  repairs("viewer.world == 'world_nether'", 'World world_nether');
  repairs("viewer.gameMode == 'creative'", 'Creative');
  repairs(
    'world.time > 13000 && viewer.level >= 40',
    'Time of day 13001, Level 40',
  );
  repairs("viewer.ping > 200 || inGroup('viewer', 'staff')", 'Ping 201');
  repairs("oneOf(viewer.world, ['arena', 'lobby'])", 'World arena');
  repairs(
    'viewer.level > 40',
    'Permission gloss.board.vip, Level 41',
    permission: 'gloss.board.vip',
  );

  test('nothing to offer', () {
    final Sample sample = Sample();
    SampleChange? of(Object? condition) =>
        SampleChange.towards(<Object?>[condition], sample);
    expect(of('viewer.health > 5'), isNull, reason: 'it holds');
    expect(of(false), isNull);
    expect(of('time.seconds % 10 < 0'), isNull);
    expect(of('state.visits > 3'), isNull);
    expect(of('viewer.health > 5000'), isNull, reason: 'no player has that');
    expect(of('viewer.health <'), isNull);
    expect(sample.isDefault, isTrue);
  });
}
