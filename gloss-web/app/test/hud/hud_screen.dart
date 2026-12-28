import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show PlatformSlot;
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/host/chat_filters.dart';
import 'package:gloss_editor/host/host_images.dart';
import 'package:gloss_editor/logic/validation.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// The editor with one document of [kind] that says [document], and others of
/// that kind [beside] it, or [others] of any kind.
Future<ScreenDriver> openHud(
  WorkspaceDocKind kind,
  Map<String, Object?> document, {
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
  ChatFilters filters = const NoChatFilters(),
  HostImages images = const NoHostImages(),
  bool lessMotion = false,
  Map<String, Map<String, Object?>> beside =
      const <String, Map<String, Object?>>{},
  List<(WorkspaceDocKind, String, Map<String, Object?>)> others =
      const <(WorkspaceDocKind, String, Map<String, Object?>)>[],
}) async {
  final MemoryHost host = MemoryHost(
    filters: filters,
    images: images,
    page: MemoryPage(reducesMotion: lessMotion),
  );
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  for (final (WorkspaceDocKind kind, String id, Map<String, Object?> json)
      in <(WorkspaceDocKind, String, Map<String, Object?>)>[
        for (final MapEntry<String, Map<String, Object?>> other
            in beside.entries)
          (kind, other.key, other.value),
        ...others,
      ]) {
    workspace.create(
      title: id,
      runtimeId: id,
      json: jsonEncode(json),
      kind: kind,
    );
  }
  workspace.create(title: kind.name, json: jsonEncode(document), kind: kind);
  await workspace.writesSettled;
  workspace.dispose();
  final ScreenDriver screen = await ScreenDriver.open(
    host: host,
    width: width,
    touch: width < 500,
    mode: mode,
  );
  // The things on the screen have a place once the font is read.
  await screen.until(() => HudPack.of(host).font != null);
  return screen;
}

extension HudScreen on ScreenDriver {
  EditorStore get store => session.open!.store;

  /// What the file says at [path].
  Object? file(String path) => JsonPath(path).read(store.authoredJson);

  /// What the document has wrong.
  List<String> get issues => <String>[
    for (final HuiIssue issue in store.issues) issue.message,
  ];

  /// Opens a part where it can be changed: beside the stage, or in its own tab
  /// on a phone.
  Future<void> openPart(PartRef part) {
    page.run(() => session.editPart(part));
    return settle();
  }

  /// Presses "+" of the group [id] for [what].
  Future<void> add(String id, {int what = 0, PartRef? within}) {
    final PartTree parts = session.parts!;
    final OpenPart? holder = within == null ? null : parts.find(within);
    final PartGroup group = (holder?.group?.below ?? parts.spec.groups)
        .firstWhere((PartGroup group) => group.id == id);
    page.run(() => parts.add(group, group.add[what], within: holder));
    return settle();
  }

  List<OpenPart> parts(String id, {PartRef? within}) {
    final PartTree tree = session.parts!;
    final OpenPart? holder = within == null ? null : tree.find(within);
    return tree.entries(
      (holder?.group?.below ?? tree.spec.groups).firstWhere(
        (PartGroup group) => group.id == id,
      ),
      within: holder,
    );
  }

  Future<void> showDesign() async {
    page.run(() => session.showView(EditorView.visual));
    return settle();
  }

  /// What Undo would take back.
  String? get undoLabel => store.undoLabel;

  Future<void> undo() {
    page.run(store.performUndo);
    return settle();
  }

  /// The clock of the stages stands at [ms].
  Future<void> at(int ms) {
    page.run(() => session.playback.showAt(ms));
    return settle();
  }

  /// The run of the stage stands at [tick].
  Future<void> seek(double tick) {
    page.run(() => session.playback.seek(tick));
    return settle();
  }

  /// Types [line] into the chat of the stage and sends it.
  Future<void> say(String line) async {
    await type('Message', line);
    return key('Enter');
  }

  /// Presses what is called [name] on the player's screen.
  Future<void> pressStage(String name) {
    hud(name)!.tap();
    return settle();
  }

  /// What is on the player's screen now, laid out as for a window of 320x240.
  HudState get onScreen => page.widgets<HudView>().single.now();

  HudSheet get sheet =>
      onScreen.lay(HudSheet(HudPack.of(session.host).font!, 320, 240));

  /// The canvas of the player's screen.
  DrawnPicture get canvas => page
      .widgets<PlatformSlot<DrawnPicture>>()
      .map((PlatformSlot<DrawnPicture> slot) => slot.data)
      .singleWhere((DrawnPicture picture) => !picture.inverts);

  /// The pointer goes along [way], in pixels of the game. It lets go at the
  /// end, or is taken away when it is [lost].
  Future<void> dragOver(
    List<(int, int)> way, {
    bool touch = false,
    bool lost = false,
    Future<void> Function()? between,
  }) async {
    StagePoint at((int, int) place) =>
        StagePoint(place.$1 * 2.0, place.$2 * 2.0, touch: touch);
    page.run(() => canvas.input.onPress!(at(way.first)));
    await settle();
    for (final (int, int) place in way.skip(1)) {
      page.run(() => canvas.input.onMove!(at(place)));
      await settle();
    }
    await between?.call();
    page.run(() => canvas.input.onRelease!(lost ? null : at(way.last)));
    return settle();
  }

  PageFind? hud(String name) =>
      controls.where((PageFind control) => control.name == name).firstOrNull;

  /// What stands in the chat of the game, line by line.
  String get chat => <String>[
    for (final HudView view in page.widgets<HudView>())
      if (view.now().chat case final HudChat chat)
        for (final HudChatLine line in chat.lines)
          if (chat.open || HudChat.alphaFor(line.age) > 0) line.text.plain,
  ].join('\n');

  /// The texts of the stage called [label], from top to bottom.
  List<String> textsIn(String label) {
    final List<String> lines = page.outline.split('\n');
    final int start = lines.indexWhere(
      (String line) => line.trim().startsWith('group "$label'),
    );
    if (start < 0) return const <String>[];
    int depth(String line) => line.length - line.trimLeft().length;
    return <String>[
      for (final String line
          in lines
              .skip(start + 1)
              .takeWhile((String line) => depth(line) > depth(lines[start])))
        if (line.trim().startsWith('"'))
          line.trim().substring(1, line.trim().length - 1),
    ];
  }

  /// The title of a group of settings. How many entries it has and how many
  /// settings are set belong to its name.
  PageFind? group(String title) => controls
      .where(
        (PageFind control) =>
            RegExp('^${RegExp.escape(title)}( Entries)?( \\d.*)?\$')
                .hasMatch(control.name),
      )
      .firstOrNull;

  Future<void> pressGroup(String title) {
    group(title)!.tap();
    return settle();
  }

  void expectNothingWrong() => expect(page.faults, isEmpty);
}

const PartRef defaultLook = PartRef('looks', LookSpec.defaultKey);
