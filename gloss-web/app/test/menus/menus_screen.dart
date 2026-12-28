import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show BoxArea;
import 'package:gloss_editor/logic/hui_geometry.dart'
    show huiTextTrueRenderBias;
import 'package:gloss_editor/logic/viewport_math.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/recording_brush.dart';
import '../support/screen_driver.dart';

const String canvas = 'Menu canvas';

typedef Spot = ({double x, double y});

/// A button with a text, at [x] and [y] blocks from the middle of the menu.
Map<String, Object?> button(
  String id,
  double x,
  double y, {
  double z = 0,
  Map<String, Object?>? hitbox,
  List<Object?> actions = const <Object?>[],
  String text = 'Press',
}) => <String, Object?>{
  'id': id,
  'offset': <num>[x, y, z],
  'data': <String, Object?>{
    'type': 'button',
    'highlightModifier': 0.05,
    'hitbox': ?hitbox,
    'icon': <String, Object?>{'type': 'text', 'text': text},
    'actions': actions,
  },
};

Map<String, Object?> menuOf(
  List<Object?> components, [
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'offset': <num>[0, 1.7, 2.5],
  'lockPosition': false,
  'followPlayer': false,
  'closeOnDeath': false,
  'closeOnTeleport': false,
  'components': components,
  ...more,
};

/// Three buttons far enough from each other that no guide takes a drag which
/// stays near.
final Map<String, Object?> threeButtons = menuOf(<Object?>[
  button('one', -2, 1),
  button('two', 0, 0),
  button('three', 2, -1),
]);

/// The editor with one menu open, from [json] or the fixture.
Future<ScreenDriver> openMenu({
  Object? json,
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
}) async {
  final MemoryHost host = MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  workspace.create(
    title: 'shop',
    json: json == null ? fixtureText(WorkspaceDocKind.menu) : jsonEncode(json),
    kind: WorkspaceDocKind.menu,
  );
  await workspace.writesSettled;
  workspace.dispose();
  final ScreenDriver screen = await ScreenDriver.open(
    host: host,
    width: width,
    touch: width < 500,
    mode: mode,
  );
  await screen.settle();
  if (width >= 500) {
    screen.page.window.place('menu-canvas', const BoxArea(300, 100, 800, 500));
    screen.paint(canvas);
  }
  await screen.settle();
  return screen;
}

extension MenuScreen on ScreenDriver {
  EditorStore get store => session.open!.store;

  Object? file(String path) => JsonPath(path).read(store.authoredJson);

  int get steps => store.undo.undoDepth;

  HuiViewport get view => paint(canvas).viewport;

  /// Where a point of the menu, in blocks from its middle, is on the canvas.
  Spot at(double x, double y) {
    final Vec3 middle = store.menu.offset;
    final ScreenPoint point = view.worldToScreen(
      middle.x + x * store.previewUiScale,
      middle.y + y * store.previewUiScale,
    );
    return (x: point.x, y: point.y);
  }

  Spot of(String id) {
    final HuiComponent component = store.lookComponents.firstWhere(
      (HuiComponent each) => each.id == id,
    );
    return on(component.offset.x, component.offset.y);
  }

  /// The middle of a line of text whose component is at [x] and [y].
  Spot on(double x, double y) => at(x, y - huiTextTrueRenderBias);

  Future<void> tap(
    Spot spot, {
    bool shift = false,
    bool touch = false,
    int presses = 1,
    int button = 0,
  }) {
    final StagePoint point = StagePoint(
      spot.x,
      spot.y,
      shift: shift,
      touch: touch,
      presses: presses,
      button: button,
    );
    page.run(() {
      input(canvas).onPress!(point);
      if (button == 2) input(canvas).onMenu!(point);
      input(canvas).onRelease!(point);
    });
    return settle();
  }

  /// Presses, moves in steps and stays pressed until [letGo].
  Future<void> pull(
    Spot from,
    Spot to, {
    bool shift = false,
    bool alt = false,
    bool touch = false,
    int button = 0,
    int presses = 1,
    bool letGo = true,
  }) async {
    StagePoint point(double part) => StagePoint(
      from.x + (to.x - from.x) * part,
      from.y + (to.y - from.y) * part,
      shift: shift,
      alt: alt,
      touch: touch,
      button: button,
      presses: presses,
    );
    page.run(() => input(canvas).onPress!(point(0)));
    for (final double part in const <double>[.25, .5, .75, 1]) {
      page.run(() => input(canvas).onMove!(point(part)));
      await settle();
    }
    if (letGo) page.run(() => input(canvas).onRelease!(point(1)));
    return settle();
  }

  Future<void> undo() {
    page.run(store.performUndo);
    return settle();
  }

  List<double> offsetOf(String id) {
    final Vec3 offset = store.lookComponents
        .firstWhere((HuiComponent each) => each.id == id)
        .offset;
    return <double>[offset.x, offset.y, offset.z];
  }

  RecordingBrush get drawn => paint(canvas);
}
