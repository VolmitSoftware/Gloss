import 'package:block_stage/block_stage.dart' show Vector3;
import 'package:gloss_editor/config/showcase_flavor.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/world/world_items.dart';
import 'package:test/test.dart';

void main() {
  final GlossRealDropPresentation look = GlossRealDropPresentation();

  Vector3 rests(LyingItem item) =>
      item.placeAt(item.since + item.way.restsAt + 100.0);

  WorldItems laid([List<Vector3> spots = const <Vector3>[Vector3(4, 0, 0)]]) =>
      WorldItems()
        ..follow((ShowcaseDrop _, {required bool isInWater}) => look, null)
        ..reset(spots, 1000);

  test('an item lies on its spot from the beginning', () {
    final WorldItems items = laid();
    final LyingItem sword = items.lying.single;
    final Vector3 at = sword.placeAt(1000);
    expect((at - const Vector3(4, 0, 0)).length, lessThan(.05));
    expect((sword.placeAt(5000) - at).length, lessThan(.01));
  });

  test('a thrown item flies where the player looks, further up or down', () {
    final WorldItems items = laid(const <Vector3>[])..slot = 1;
    LyingItem thrown(double pitch) =>
        items.drop(Vector3.zero, yaw: -90, pitch: pitch, eyes: 1.62, tick: 0)!;
    final Vector3 straight = rests(thrown(0));
    expect(straight.x, greaterThan(2.5));
    expect(straight.z.abs(), lessThan(.6));
    expect(rests(thrown(70)).x, lessThan(straight.x - 1));
    expect(rests(thrown(-35)).x, greaterThan(rests(thrown(35)).x));
  });

  test('throwing takes one of the stack, and an empty hand throws nothing', () {
    final WorldItems items = laid(const <Vector3>[])..slot = 1;
    final int before = items.held!.amount;
    items.drop(Vector3.zero, yaw: 0, pitch: 0, eyes: 1.62, tick: 0);
    expect(items.held!.amount, before - 1);
    items.slot = 8;
    expect(items.held, isNull);
    expect(
      items.drop(Vector3.zero, yaw: 0, pitch: 0, eyes: 1.62, tick: 0),
      isNull,
    );
  });

  test('walking over a thrown item takes it after forty ticks', () {
    final WorldItems items = laid(const <Vector3>[])..slot = 1;
    final int before = items.held!.amount;
    final LyingItem item = items.drop(
      Vector3.zero,
      yaw: 0,
      pitch: 0,
      eyes: 1.62,
      tick: 0,
    )!;
    expect(items.take(rests(item), 39), isEmpty);
    expect(items.take(rests(item) + const Vector3(3, 0, 0), 60), isEmpty);
    expect(items.take(rests(item), 60).single.amount, 1);
    expect(items.lying, isEmpty);
    expect(items.held!.amount, before);
  });

  test('what is given goes to the same stack first, then to a free slot', () {
    final WorldItems items = laid(const <Vector3>[]);
    final ShowcaseDrop held = items.hotbar[1]!;
    expect(items.give(counted(held, 2)), 0);
    expect(items.hotbar[1]!.amount, held.amount + 2);
    items.give(stackNamed('minecraft:emerald', 5));
    expect(
      items.hotbar.nonNulls.map((ShowcaseDrop it) => it.material),
      contains('emerald'),
    );
    expect(items.remove('emerald', 3), 3);
    expect(items.countOf('minecraft:emerald'), 2);
  });

  test('an item thrown over the pool stays in it', () {
    final WorldItems items = laid(const <Vector3>[])..slot = 1;
    final LyingItem item = items.drop(
      const Vector3(8, 0, .5),
      yaw: -90,
      pitch: 0,
      eyes: 1.62,
      tick: 0,
    )!;
    expect(item.isInWater, isTrue);
    expect(rests(item).y, inInclusiveRange(-1, -.05));
    expect(rests(item).x, inInclusiveRange(9, 16));
  });
}
