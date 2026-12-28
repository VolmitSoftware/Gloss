import 'dart:async';
import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../dialogs/dialog_parts.dart';
import '../frame/dialog_box.dart';
import '../frame/dialogs.dart';
import '../frame/kit_words.dart';
import '../frame/reading_order.dart';
import '../l10n/hui_localizations.dart';
import '../logic/document_presets.dart';
import '../logic/image_paths.dart' show huiFormatBytes;
import '../logic/sync_history.dart';
import '../model/json_codec.dart' show huiWriteJson;
import '../server/server_parts.dart' show dateText;
import '../services/editor_sync.dart';
import '../services/editor_sync_controller.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart' show StoreDocuments;
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'line_changes.dart';
import 'row_parts.dart' show Fills;

/// What the server kept of a document, to look at and to go back to.
class VersionsDialog extends StatefulWidget {
  const VersionsDialog({required this.documentId, super.key});

  final String documentId;

  @override
  State<VersionsDialog> createState() => _VersionsDialogState();
}

class _VersionsDialogState extends State<VersionsDialog> {
  final WorkListPlace _place = WorkListPlace();

  /// Read versions: the text, or null when the server has it no more.
  final Map<int, String?> _read = <int, String?>{};
  int? _chosen;
  String? _failure;

  /// On a phone the text takes the place of the list.
  bool _showsText = false;

  static const BoxStyle _panes = BoxStyle(
    display: BoxDisplay.flex,
    columnGap: Length.px(8),
    grow: 1,
    minHeight: Length.zero,
    minWidth: Length.zero,
  );
  static const BoxStyle _list = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    width: Length.px(280),
    shrink: 0,
    minHeight: Length.zero,
    on: <BoxOn>[
      BoxOn(
        BoxWhen.atMost(WorkSize.narrow),
        BoxStyle(width: Length.percent(100)),
      ),
    ],
  );
  static const BoxStyle _text = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(6),
    grow: 1,
    basis: Length.zero,
    minHeight: Length.zero,
    minWidth: Length.zero,
  );

  Future<void> _choose(
    EditorSyncController sync,
    SyncHistoryVersion version,
  ) async {
    setState(() {
      _chosen = version.version;
      _failure = null;
      _showsText = true;
    });
    if (_read.containsKey(version.version)) return;
    String? text;
    String? failure;
    try {
      text = await sync.historyVersion(version);
      if (text != null) text = huiWriteJson(jsonDecode(text));
    } on EditorSyncFailure catch (error) {
      failure = error.message;
    } on FormatException {
      failure = huiText('This version cannot be read.');
    }
    if (!mounted) return;
    setState(() {
      if (failure == null) {
        _read[version.version] = text;
      } else if (_chosen == version.version) {
        _failure = failure;
      }
    });
  }

  void _restore(OpenWorkspace open, SyncHistoryVersion version, String text) {
    final EditorSession session = EditorScope.of(context);
    if (!open.store.openDocument(widget.documentId)) return;
    final String? problem = open.sync!.restoreHistoryVersion(version, text);
    if (problem != null) {
      session.messages.problem(problem);
      return;
    }
    DialogScope.of(context).close();
    session.messages.undoStep(
      huiText('Restored the version of {time}', <String, Object?>{
        'time': dateText(_timeOf(version)),
      }),
      open.store,
      slot: 'document',
    );
  }

  (String, String, Set<int>)? _compared;

  /// The lines of [text] that the open document has not.
  Set<int> _changesOf(WorkspaceDoc document, String text) {
    final String now = EditorScope.of(context).documents.jsonOf(document);
    final (String, String, Set<int>)? before = _compared;
    if (before != null && before.$1 == now && identical(before.$2, text)) {
      return before.$3;
    }
    final Set<int> changed = changedLines(huiWriteJson(jsonDecode(now)), text);
    _compared = (now, text, changed);
    return changed;
  }

  static DateTime _timeOf(SyncHistoryVersion version) =>
      DateTime.fromMillisecondsSinceEpoch(version.version);

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    final OpenWorkspace? open = session.open;
    final EditorSyncController? sync = open?.sync;
    final WorkspaceDoc? document = open?.workspace.byId(widget.documentId);
    if (sync == null || document == null) return const SizedBox.shrink();
    List<SyncHistoryVersion> versions() => switch ((
      editorSyncWireKindOf(document),
      editorSyncRuntimeIdOf(document),
    )) {
      // The server files its versions under the name of the folder.
      (final String kind, final String id) => sync.history.forDocument(
        DocumentPresets.collection(kind) ?? kind,
        id,
      ),
      _ => const <SyncHistoryVersion>[],
    };
    return Watch<(bool, int)>(
      on: <Listenable>[sync],
      pick: () => (sync.connectionStatus.online, versions().length),
      builder: (BuildContext context, (bool, int) _) =>
          _dialog(open!, sync, document, versions()),
    );
  }

  Widget _dialog(
    OpenWorkspace open,
    EditorSyncController sync,
    WorkspaceDoc document,
    List<SyncHistoryVersion> versions,
  ) {
    final bool narrow = PageWindow.of(context).width <= WorkSize.narrow;
    final SyncHistoryVersion? chosen = versions
        .where((SyncHistoryVersion version) => version.version == _chosen)
        .firstOrNull;
    final String? text = _read[_chosen];
    final bool canRestore =
        chosen != null &&
        text != null &&
        !open.readOnly &&
        _changesOf(document, text).isNotEmpty;
    return DialogBox(
      title: huiText('Versions of {name}', <String, Object?>{
        'name': document.title,
      }),
      width: 1040,
      actions: <Widget>[
        if (narrow && _showsText)
          Button.outline(
            label: huiText('Versions'),
            icon: backIcon(context)(size: IconSize.sm),
            size: ButtonSize.sm,
            onPressed: () => setState(() => _showsText = false),
          ),
        if (versions.isNotEmpty)
          Button(
            label: huiText('Restore'),
            size: ButtonSize.sm,
            disabled: !canRestore,
            onPressed: canRestore ? () => _restore(open, chosen, text) : null,
          ),
      ],
      child: DialogRoom(
        height: 600,
        child: versions.isEmpty
            ? _empty(sync)
            : StyledBox(
                styles: const <BoxStyle>[_panes],
                children: <Widget>[
                  if (!narrow || !_showsText)
                    StyledBox(
                      styles: const <BoxStyle>[_list],
                      children: <Widget>[_listOf(sync, versions)],
                    ),
                  if (!narrow || _showsText)
                    StyledBox(
                      styles: const <BoxStyle>[_text],
                      children: _textOf(open, sync, document, chosen),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _empty(EditorSyncController sync) => sync.connectionStatus.online
      ? WorkEmpty(
          title: huiText('No stored versions yet'),
          icon: ArcaneIcon.history,
        )
      : WorkEmpty(
          title: huiText('Not connected'),
          icon: ArcaneIcon.history,
          actions: <Widget>[
            Button.outline(
              label: huiText('Reconnect'),
              size: ButtonSize.sm,
              onPressed: sync.reconnect,
            ),
          ],
        );

  Widget _listOf(
    EditorSyncController sync,
    List<SyncHistoryVersion> versions,
  ) => WorkLongList(
    label: huiText('Versions'),
    words: KitWords.list,
    place: _place,
    rowHeight: 44,
    ids: <String>[
      for (final SyncHistoryVersion version in versions) '${version.version}',
    ],
    row: (int index) {
      final SyncHistoryVersion version = versions[index];
      final String time = dateText(_timeOf(version));
      return WorkRow(
        id: 'version-${version.version}',
        name: '$time, ${version.sourceLabel}, ${huiFormatBytes(version.bytes)}',
        content: _VersionText(
          time,
          version.sourceLabel,
          huiFormatBytes(version.bytes),
        ),
        active: version.version == _chosen,
        onTap: () => unawaited(_choose(sync, version)),
      );
    },
  );

  List<Widget> _textOf(
    OpenWorkspace open,
    EditorSyncController sync,
    WorkspaceDoc document,
    SyncHistoryVersion? chosen,
  ) {
    if (chosen == null) {
      return <Widget>[
        WorkEmpty(title: huiText('Choose a version'), icon: ArcaneIcon.history),
      ];
    }
    if (_failure case final String failure) {
      return <Widget>[
        WorkEmpty.failed(
          title: failure,
          actions: <Widget>[
            Button.outline(
              label: huiText('Try again'),
              size: ButtonSize.sm,
              onPressed: () => unawaited(_choose(sync, chosen)),
            ),
          ],
        ),
      ];
    }
    if (!_read.containsKey(chosen.version)) {
      return <Widget>[
        WorkLoading(
          huiText('Loading'),
          after: const Duration(milliseconds: 200),
        ),
      ];
    }
    final String? text = _read[chosen.version];
    if (text == null) {
      return <Widget>[
        WorkEmpty(
          title: huiText('The server no longer keeps that version'),
          icon: ArcaneIcon.history,
        ),
      ];
    }
    final Set<int> changed = _changesOf(document, text);
    final String message = huiText('Differs from the open document');
    return <Widget>[
      QuietText(
        changed.isEmpty
            ? huiText('Same as the open document')
            : huiPlural(
                'versions.changed',
                changed.length,
                oneEnglish: '{count} line differs from the open document',
                otherEnglish: '{count} lines differ from the open document',
              ),
        status: true,
      ),
      Fills(
        child: WorkCode(
          key: ValueKey<int>(chosen.version),
          label: dateText(_timeOf(chosen)),
          text: text,
          coloring: jsonColoring,
          readOnly: true,
          words: KitWords.code,
          problems: <WorkProblem>[
            for (final int line in changed)
              WorkProblem.at(message, line: line + 1, tone: WorkTone.accent),
          ],
          onChanged: (String _) {},
        ),
      ),
    ];
  }
}

/// When a version was taken, where it came from and how large it is.
class _VersionText extends StatelessWidget {
  const _VersionText(this.time, this.source, this.size);

  final String time, source, size;

  static const BoxStyle _box = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    minWidth: Length.zero,
    leading: 1.35,
  );

  @override
  Widget build(BuildContext context) => StyledBox(
    tag: BoxTag.span,
    styles: const <BoxStyle>[_box],
    children: <Widget>[
      StyledBox.text(time, reading: BoxReading.ofText),
      QuietText('$source, ${inOwnOrder(context, size)}'),
    ],
  );
}
