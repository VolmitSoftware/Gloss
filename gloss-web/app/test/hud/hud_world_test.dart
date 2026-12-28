import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/hud/hud_world.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import '../world/world_reading.dart' show WorldReading;
import 'hud_screen.dart' show HudScreen, openHud;

const Map<String, Object?> _board = <String, Object?>{
  'schemaVersion': 2,
  'revision': 1,
  'select': <String, Object?>{'priority': 0, 'when': 'true'},
  'show': true,
  'presentation': <String, Object?>{
    'title': 'Market',
    'lines': <Object?>['Coins'],
    'hideNumbers': false,
  },
  'variants': <Object?>[],
  'objectives': <String, Object?>{'belowName': <String, Object?>{}},
};

Future<ScreenDriver> _open() async {
  final ScreenDriver screen = await openHud(
    WorkspaceDocKind.scoreboard,
    _board,
  );
  await screen.showDesign();
  return screen;
}

void main() {
  test('should_look_over_the_meadow_as_a_player_does', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    expect(screen.world, same(HudWorld.meadow));
    expect(screen.things, isEmpty);
    final Eye eye = screen.world.rig.eye;
    expect(eye.fieldOfView, 70);
    expect(eye.place.y, closeTo(1.62, 1e-9));
    expect(eye.pitch, closeTo(0, 1e-9));
  });

  test('should_put_somebody_where_his_name_is_drawn', () async {
    final ScreenDriver screen = await _open();
    await HudScreen(screen).openPart(const PartRef('objectives', 'belowName'));
    await screen.see();
    expect(screen.world, same(HudWorld.somebody));
    final Figure somebody = screen.figure('somebody')!;
    expect(somebody.parts, isNotEmpty);
    final Eye eye = screen.world.rig.eye;
    final Vector3 away = eye.place - somebody.place.translation;
    expect(away.x, closeTo(0, 1e-9));
    expect(away.z, closeTo(3, 1e-9));
  });
}
