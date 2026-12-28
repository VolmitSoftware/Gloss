/// The page with nothing but one stage of a test, on a real document.
library;

import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:gloss_editor/frame/kit_words.dart';
import 'package:gloss_editor/frame/stage_view.dart';
import 'package:gloss_editor/property/property_context.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_scope.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// Opens the fixture of [kind] and draws [stage] for it, with the catalogs,
/// which build the stage again when they come.
Future<ScreenDriver> openStage(
  WorkspaceDocKind kind,
  Widget Function(PropertyContext part) stage,
) async {
  final ScreenDriver screen = await ScreenDriver.open(
    host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
    app: (MemoryHost host) => _StageApp(host, stage),
  );
  await screen.until(() => screen.session.catalogs.loaded);
  return screen;
}

class _StageApp extends StatefulWidget {
  const _StageApp(this.host, this.stage);

  final MemoryHost host;
  final Widget Function(PropertyContext part) stage;

  @override
  State<_StageApp> createState() => _StageAppState();
}

class _StageAppState extends State<_StageApp> {
  late final EditorSession _session = EditorSession(widget.host);

  @override
  void initState() => unawaited(_session.start());

  @override
  void dispose() => _session.dispose();

  @override
  Widget build(BuildContext context) => WorkKeyNames(
    names: KitWords.keys,
    child: WorkPage(
      theme: _session.theme,
      child: EditorScope(session: _session, child: _Stage(widget.stage)),
    ),
  );
}

class _Stage extends StatelessWidget {
  const _Stage(this.stage);

  final Widget Function(PropertyContext part) stage;

  @override
  Widget build(BuildContext context) {
    EditorScope.of(context)
      ..window = PageWindow.of(context)
      ..services = context.services;
    return StageView((KindSpec _, PropertyContext part) => stage(part));
  }
}
