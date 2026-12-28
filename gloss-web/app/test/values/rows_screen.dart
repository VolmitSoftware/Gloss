/// Properties with nothing but the rows of a test, on a real document.
library;

import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';
import 'package:gloss_editor/frame/kit_words.dart';
import 'package:gloss_editor/frame/overlays.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/property_context.dart';
import 'package:gloss_editor/property/property_table.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_scope.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/session/open_workspace.dart';
import 'package:gloss_editor/session/watch.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

/// Opens the fixture of [kind] in [host], with the values of [json] in it, and
/// shows [rows] of it.
Future<ScreenDriver> openRows(
  WorkspaceDocKind kind,
  List<RowSpec> rows, {
  Map<String, Object?>? json,
  List<WorkspaceDocKind> beside = const <WorkspaceDocKind>[],
  EditorMode mode = EditorMode.advanced,
  double width = 1440,
  MemoryHost? host,
}) async {
  final ScreenDriver screen = await ScreenDriver.open(
    host: await fixtureHost(
      kinds: <WorkspaceDocKind>[kind, ...beside],
      host: host,
    ),
    app: (MemoryHost host) => _RowsApp(host, _RowsSpec(kind, rows)),
    mode: mode,
    width: width,
  );
  if (json != null) await screen.put(json);
  return screen;
}

extension RowsScreen on ScreenDriver {
  /// A value of the open document.
  Object? value(String path) => session.open!.document.read(JsonPath(path));

  /// Whether the file has it.
  bool isWritten(String path) =>
      session.open!.document.isWritten(JsonPath(path));

  /// The whole document as text, for "nothing changed".
  String get file => session.open!.store.codeText;

  /// Puts the values of [json] into the document.
  Future<void> put(Map<String, Object?> json) {
    page.run(() {
      final String? problem = session.open!.document.change(
        (Map<String, Object?> document) => <String, Object?>{
          ...document,
          ...jsonDecode(jsonEncode(json)) as Map<String, Object?>,
        },
        step: 'test',
      );
      if (problem != null) throw StateError(problem);
    });
    return settle();
  }

  Future<void> undo() {
    page.run(session.open!.store.performUndo);
    return settle();
  }
}

final class _RowsSpec extends KindSpec {
  _RowsSpec(this.kind, List<RowSpec> rows)
    : page = PageSpec(<GroupSpec>[
        GroupSpec(
          id: 'rows',
          label: const Words('Rows'),
          open: true,
          rows: rows,
        ),
      ]);

  @override
  final WorkspaceDocKind kind;
  @override
  final PageSpec page;
  @override
  Widget stage(PropertyContext context) => const SizedBox.shrink();
}

class _RowsApp extends StatefulWidget {
  const _RowsApp(this.host, this.spec);

  final MemoryHost host;
  final KindSpec spec;

  @override
  State<_RowsApp> createState() => _RowsAppState();
}

class _RowsAppState extends State<_RowsApp> {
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
      overlays: <Widget>[
        EditorScope(session: _session, child: const Overlays()),
        ArcaneSonner(manager: _session.toasts, offset: 38),
        WorkQuestionDialog(_session.ui.questions),
      ],
      child: EditorScope(session: _session, child: _Rows(widget.spec)),
    ),
  );
}

class _Rows extends StatelessWidget {
  const _Rows(this.spec);

  final KindSpec spec;

  @override
  Widget build(BuildContext context) => WatchOpen<Object?>(
    pick: (EditorSession session, OpenWorkspace open) => (
      open.workspace.activeId,
      open.store.documentRevision,
      open.locked,
      session.advanced,
      session.ui.reveal?.number,
      session.catalogs,
      open.images.revision,
      open.store.hasActiveDocument,
    ),
    builder: (BuildContext context, OpenWorkspace open, Object? seen) {
      if (!open.store.hasActiveDocument) return const SizedBox.shrink();
      final EditorSession session = EditorScope.of(context)
        ..window = PageWindow.of(context)
        ..services = context.services;
      final PartTree parts = PartTree(
        spec,
        PartContext.document(session, open),
      );
      return PropertyTable(
        part: parts.whole,
        parts: parts,
        around: (session.advanced, open.locked, session.catalogs),
      );
    },
  );
}
