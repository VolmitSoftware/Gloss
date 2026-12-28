import 'package:arcane_ui_test/arcane_ui_test.dart' hide TextRun;
import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_corners.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:gloss_editor/stage/world_stage_view.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/pack_models.dart';
import '../support/screen_driver.dart';

/// The editor with one document of [kind], in Properties and on its stage.
Future<ScreenDriver> openKind(
  WorkspaceDocKind kind, {
  double width = 1440,
  bool touch = false,
  EditorMode? mode,
  bool stands = false,
}) async => ScreenDriver.open(
  host: await fixtureHost(
    kinds: <WorkspaceDocKind>[kind],
    host: MemoryHost(page: MemoryPage(reducesMotion: stands)),
  ),
  width: width,
  touch: touch,
  mode: mode ?? EditorMode.advanced,
);

/// What stands in the world of the stage. The page draws it, so a test reads
/// what the stage gave to it.
extension WorldReading on ScreenDriver {
  WorldStageView get worldView => page.widgets<WorldStageView>().first;
  WorldController get world => worldView.world;

  /// What is on the screen of the player.
  HudState get hud => page.widgets<HudView>().first.now();

  /// What the chat of the player says, line by line.
  String get chat => <String>[
    for (final HudChatLine line in hud.chat?.lines ?? const <HudChatLine>[])
      line.text.plain,
  ].join('\n');
  Iterable<StageThing> get things => world.stage.things;

  /// The thing [key], or null while it does not stand there.
  StageThing? thing(String key) => world.stage[key];
  Figure? figure(String key) => thing(key) as Figure?;
  WorldText? written(String key) => thing(key) as WorldText?;

  /// Those whose key starts with [prefix].
  List<StageThing> all(String prefix) => things
      .where((StageThing it) => it.key.startsWith(prefix))
      .toList(growable: false);

  /// The lines of the text [key] without their colours.
  List<String> lines(String key) => <String>[
    for (final List<TextRun> row in written(key)?.rows ?? const <Never>[])
      row.map((TextRun run) => run.text).join(),
  ];

  /// Puts what the pack has into the world, and lets it draw a picture of
  /// [width] by [height].
  Future<void> see({double width = 960, double height = 640}) async {
    final WorldModels models = await packModels();
    page.run(() {
      host.world.models = models;
      host.world.state = WorldPackState.ready;
      world.resize(width, height);
    });
    await settle();
    _draw();
    await settle();
  }

  void _draw() => page.run(
    () => world.seen = StageFrame.of(
      world.stage,
      eye: world.rig.eye,
      time: world.time?.call() ?? 0,
      width: world.widthPx,
      height: world.heightPx,
    ),
  );

  /// Presses the middle of what the last picture shows of [key].
  Future<void> pressOn(String key, {bool second = false}) async {
    _draw();
    final List<ScreenPoint> corners = world.seen!.cornersOf(key)!;
    double x = 0, y = 0;
    for (final ScreenPoint corner in corners) {
      x += corner.x / corners.length;
      y += corner.y / corners.length;
    }
    await pressAt(x, y, second: second);
  }

  /// Presses the point [at] of the world.
  Future<void> pressIn(Vector3 at) async {
    _draw();
    final ScreenPoint point = world.seen!.locate(at)!;
    await pressAt(point.x, point.y);
  }

  /// Takes hold of the handle [key] and moves it by [x] and [y] pixels.
  Future<void> pull(String key, {double x = 0, double y = 0}) async {
    _draw();
    final StageThing? handle = thing(key);
    final ScreenPoint at = handle is StageLines
        ? world.seen!.locate(
            Vector3(handle.ends[0], handle.ends[1], handle.ends[2]),
          )!
        : world.seen!.find(key)!.corners!.first;
    page.run(() {
      final WorldHold hold = world.onHold!(StagePoint(at.x, at.y))!;
      hold.move(StagePoint(at.x + x, at.y + y));
      hold.end(keeps: true);
    });
    await settle();
  }

  Future<void> pressAt(double x, double y, {bool second = false}) async {
    page.run(() => world.onPick!(StagePoint(x, y, button: second ? 2 : 0)));
    await settle();
  }

  /// A value of the open document.
  Object? value(String path) =>
      JsonPath(path).read(session.open!.store.authoredJson);

  Future<void> openPart(PartRef part) async {
    page.run(() => session.ui.openPart(part));
    await settle();
  }

  /// Folds a group of Properties out or in. Its button also says how many of
  /// its settings are set.
  Future<void> pressGroup(String label) => press(
    controls
        .map((PageFind control) => control.name)
        .firstWhere(
          (String name) => name == label || name.startsWith('$label '),
          orElse: () => label,
        ),
  );

  /// What "+" in Contents does for [group]. With [within] the group is one of
  /// that part.
  Future<void> addPart(String group, {String? add, PartRef? within}) async {
    final PartTree parts = session.parts!;
    final OpenPart? holder = within == null ? null : parts.find(within);
    final PartGroup list =
        (holder == null ? parts.spec.groups : holder.group!.below).firstWhere(
          (PartGroup one) => one.id == group,
        );
    final PartAdd what = add == null
        ? list.add.first
        : list.add.firstWhere((PartAdd one) => one.label.english == add);
    page.run(() => parts.add(list, what, within: holder));
    await settle();
  }

  /// Writes [next] at [path] in one step, as a row does.
  Future<void> write(String path, Object? next) async {
    page.run(
      () => session.open!.document.write(JsonPath(path), next, step: 'test'),
    );
    await settle();
  }

  /// Changes the sample, as a row of its popover does.
  Future<void> sample(void Function(Sample sample) change) async {
    page.run(() => change(session.sample));
    await settle();
  }

  /// Turns a row that only this kind has.
  Future<void> own(SampleRow row, Object? value) => sample(
    (Sample sample) =>
        sample.setExtra(session.open!.store.docType.kind, row, value),
  );

  /// Stops the clock of the stages and lets [count] ticks pass on it.
  Future<void> ticks(int count) async {
    page.run(() => session.playback.step(count));
    await settle();
  }

  /// Holds the run of the stage at [tick].
  Future<void> seek(double tick) async {
    page.run(() => session.playback.seek(tick));
    await settle();
  }

  Future<void> undo() async {
    page.run(session.open!.store.performUndo);
    await settle();
  }
}
