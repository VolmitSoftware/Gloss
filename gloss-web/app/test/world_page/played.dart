import 'dart:convert';

import 'package:block_stage/block_stage.dart' show Bounds3, Vector3, WalkRig;
import 'package:gloss_editor/host/chat_filters.dart';
import 'package:gloss_editor/services/image_library.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/session/open_workspace.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart' show HudChatLine;
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_run.dart';

import '../support/memory_host.dart';
import '../support/memory_key_values.dart';
import 'world_fixture.dart';

/// A player in the meadow, on a clock and on legs that go a tick at a time.
final class Played {
  Played(
    Iterable<ExampleDocument> documents, {
    bool joins = true,
    ChatFilters filters = const NoChatFilters(),
  }) {
    final EditorStore store = storeOf(documents);
    open = OpenWorkspace(
      workspace: store.workspace,
      images: ImageLibrary(autoLoad: false),
      store: store,
      ofTab: MemoryKeyValueStore(),
    );
    session = EditorSession(MemoryHost(filters: filters), clock: () => _ms);
    late final WalkRig rig = WalkRig(
      feet: Vector3.zero,
      calm: true,
      bobs: false,
      solids: (Bounds3 area) => <Bounds3>[
        const Bounds3(Vector3(-512, -1, -512), Vector3(512, 0, 512)),
        ...run.wall.solidsIn(area),
      ],
    );
    run = WorldRun(session, open, walk: () => rig);
    session.playback.begin();
    if (joins) run.join();
  }

  late final EditorSession session;
  late final OpenWorkspace open;
  late final WorldRun run;
  int _ms = 1766860000000;

  EditorStore get store => open.store;

  void step([int ticks = 1]) {
    for (int at = 0; at < ticks; at++) {
      _ms += 50;
      run.walk.advance(.05001);
      run.tick();
    }
  }

  /// The words in chat, the newest last.
  List<String> get chat => <String>[
    for (final HudChatLine line in run.live.chatAt(run.now)) line.text.plain,
  ];

  DocumentReading named(String kind, String name) =>
      run.documents.byId(idOf(run.documents, kind, name))!;

  void end() {
    run.dispose();
    session.dispose();
  }
}

/// A behavior that writes [says] into the chat when [trigger] happens, with
/// [more] of its options.
ExampleDocument tells(
  String trigger,
  String says, {
  String more = '',
  String name = 'tells',
}) => (
  'behavior',
  name,
  '{"schemaVersion":2,"revision":1,"enabled":true,"on":[{"trigger":"$trigger"'
      '${more.isEmpty ? '' : ',$more'},'
      '"do":[{"type":"message","message":"$says"}]}]}',
);

ExampleDocument example(String kind, String name) => ExampleSet.documents
    .firstWhere((ExampleDocument it) => it.$1 == kind && it.$2 == name);

/// [document] under another [name] with other values on its first level.
ExampleDocument changed(
  ExampleDocument document,
  String name,
  Map<String, Object?> values,
) => (
  document.$1,
  name,
  jsonEncode(<String, Object?>{
    ...jsonDecode(document.$3) as Map<String, Object?>,
    ...values,
  }),
);
