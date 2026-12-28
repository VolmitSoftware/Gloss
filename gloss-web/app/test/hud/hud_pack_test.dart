import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';

void main() {
  test('the shipped pack has the font and every sprite', () async {
    final HudPack pack = HudPack.of(MemoryHost());
    for (int wait = 0; pack.font == null && wait < 2000; wait++) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(pack.font!.width(HudLine.plain('Gloss')), 27);
    expect(pack.sprite('hud/hotbar')!.width, 182);
    expect(pack.sprite('tooltip/background')!.border, isNotNull);
    expect(pack.sprite('nothing'), isNull);
  });

  test('everything of it can be read at once', () async {
    final HudPack pack = HudPack.of(MemoryHost());
    await pack.readAll();
    expect(pack.font!.of(0x272A).ink, isNotEmpty);
    expect(pack.pixelsOf('hud/hotbar')!.width, 182);
  });
}
