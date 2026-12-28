import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress;
import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/services/image_library.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/session/open_workspace.dart';
import 'package:gloss_editor/stage/hud/hud_font.dart' show HudFont;
import 'package:gloss_editor/stage/hud/hud_mark.dart' show HudSheet, HudSpot;
import 'package:gloss_editor/stage/hud/hud_painter.dart' show HudPainter;
import 'package:gloss_editor/stage/hud/parts/chat.dart' show HudChatLine;
import 'package:gloss_editor/stage/slots.dart' show StagePoint;
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_play.dart';
import 'package:gloss_editor/world/world_run.dart';

import '../hud/hud_marks.dart' show clientFont;
import '../support/memory_host.dart';
import '../support/memory_key_values.dart';
import '../support/pack_models.dart';
import 'world_fixture.dart';

/// The meadow with everything that the pointer and the keys reach, on a clock
/// that goes a tick at a time.
final class PlayedWorld {
  PlayedWorld._(this.play, this._clock, this.width, this.height);

  static Future<PlayedWorld> open(
    Iterable<ExampleDocument> documents, {
    double width = 960,
    double height = 640,
    MemoryPictures? pictures,
  }) async {
    final EditorStore store = storeOf(documents);
    final List<int> clock = <int>[1766860000000];
    final MemoryHost host = MemoryHost(pictures: pictures);
    host.world.models = await packModels();
    final List<String> named = <String>[], opened = <String>[];
    final PlayedWorld played = PlayedWorld._(
      WorldPlay(
        EditorSession(host, clock: () => clock.single),
        OpenWorkspace(
          workspace: store.workspace,
          images: ImageLibrary(autoLoad: false),
          store: store,
          ofTab: MemoryKeyValueStore(),
        ),
        onNamed: (DocumentReading it) => named.add(it.runtimeId),
        onOpened: (DocumentReading it) => opened.add(it.runtimeId),
      ),
      clock,
      width,
      height,
    );
    played
      ..named = named
      ..opened = opened;
    played.play.world.resize(width, height);
    played.play.begin();
    await played.step(1);
    return played;
  }

  final double width, height;

  final WorldPlay play;
  final List<int> _clock;
  late final List<String> named, opened;

  WorldRun get run => play.run;

  Future<void> step([int ticks = 1]) async {
    for (int at = 0; at < ticks; at++) {
      _clock[0] += 50;
      run.walk.advance(.05001);
      run.tick();
    }
    await look();
  }

  /// Shows what there is now, as the page does with its next frame.
  Future<void> look() async {
    play.draw();
    await Future<void>.delayed(Duration.zero);
    play.world.seen = StageFrame.of(
      play.world.stage,
      eye: play.world.rig.eye,
      time: play.world.time!(),
      width: width,
      height: height,
    );
    sheet = play.hud.now.lay(
      HudSheet(_font, width ~/ gui, height ~/ gui, tick: run.now.floor()),
    );
    play.hud.over(sheet, gui);
  }

  late final double gui = HudPainter.scaleFor(width, height, 1);
  static final HudFont _font = clientFont(symbols: false);
  late HudSheet sheet;

  /// Presses what the screen of the player has under [id].
  Future<void> pressSpot(Object id) async {
    final HudSpot spot = sheet.spots.lastWhere((HudSpot it) => it.id == id);
    await pressAt(
      (spot.x + spot.width / 2) * gui,
      (spot.y + spot.height / 2) * gui,
    );
  }

  Future<void> pressAt(
    double x,
    double y, {
    int button = 0,
    int presses = 1,
  }) async {
    play.hand.pick(StagePoint(x, y, button: button, presses: presses));
    await step();
  }

  /// Presses the middle of what the last picture shows of [key].
  Future<void> pressOn(String key) async {
    play.hand.pressKey(key);
    await step();
  }

  /// Presses the point [at] of the meadow.
  Future<void> pressIn(Vector3 at) async {
    final ScreenPoint point = play.world.seen!.locate(at)!;
    await pressAt(point.x, point.y);
  }

  bool key(BoxKey key, {String? place, String? character}) =>
      play.hand.key(KeyPress(key, place: place, character: character));

  bool letter(String letter) => key(
    BoxKey.other,
    place: letter == '/' ? 'slash' : letter,
    character: letter,
  );

  List<String> get chat => <String>[
    for (final HudChatLine line in run.live.chatAt(run.now)) line.text.plain,
  ];

  DocumentReading reading(String kind, String name) =>
      run.documents.byId(idOf(run.documents, kind, name))!;

  /// Everything in the picture whose key begins with [prefix].
  List<StageThing> all(String prefix) => play.world.stage.things
      .where((StageThing it) => it.key.startsWith(prefix))
      .toList();

  void end() {
    final EditorSession session = play.session;
    play.dispose();
    session.dispose();
  }
}
