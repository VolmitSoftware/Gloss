import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/connection_words.dart';
import '../l10n/hui_localizations.dart';
import '../logic/image_paths.dart' show huiFormatBytes;
import '../services/catalogs.dart';
import '../services/image_library.dart';
import '../services/local_data_reset.dart';
import '../services/storage_service.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import '../state/workspace.dart';
import 'custom_items.dart';
import 'dialog_parts.dart';

/// What this browser keeps, and the way to erase all of it.
class StorageSettings extends StatelessWidget {
  const StorageSettings({super.key});

  /// From here on somebody should know, and from here on something is at risk.
  static const int _warnsFrom = 60;
  static const int _alarmsFrom = 80;

  static const BoxStyle _end = BoxStyle(
    padding: Insets.symmetric(
      horizontal: Length.px(WorkSize.inset),
      vertical: Length.px(8),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<int>(
      on: <Listenable>[session, ?session.localImages, ?session.local],
      pick: () => Object.hash(
        session.catalogs.customItems,
        session.local?.docs.length,
        session.local?.persistedRevision,
        session.localImages?.revision,
      ),
      builder: (BuildContext context, int _) => _rows(context, session),
    );
  }

  Widget _rows(BuildContext context, EditorSession session) {
    final Workspace? workspace = session.local;
    final ImageLibrary? images = session.localImages;
    final HuiCustomItemCatalog items = session.catalogs.customItems;
    final int percent =
        (StorageService.estimateUsageBytes() *
                100 /
                StorageService.approximateQuotaBytes)
            .round();
    return WorkProperties(
      children: <Widget>[
        WorkProperty(
          label: huiText('Browser storage'),
          tip: huiText(
            'Images and settings. A browser gives about {size} for them.',
            <String, Object?>{
              'size': huiFormatBytes(StorageService.approximateQuotaBytes),
            },
          ),
          control: DialogLine(
            children: <Widget>[
              WorkMeter(
                (percent / 100).clamp(0, 1).toDouble(),
                width: 96,
                tone: percent >= _alarmsFrom
                    ? WorkTone.problem
                    : percent >= _warnsFrom
                    ? WorkTone.warning
                    : WorkTone.accent,
              ),
              StyledBox.text('$percent%'),
            ],
          ),
          note: StorageService.isWritable
              ? null
              : huiText('image and preference storage is read-only'),
        ),
        if (workspace != null)
          WorkProperty(
            label: huiText('Documents'),
            control: StyledBox.text(
              '${workspace.docs.length}, '
              '${huiFormatBytes(workspace.estimateBytes())}',
              reading: BoxReading.ofText,
            ),
          ),
        if (images != null)
          WorkProperty(
            label: huiText('Images'),
            control: StyledBox.text(
              images.images.isEmpty
                  ? '0'
                  : '${images.images.length}, '
                        '${huiFormatBytes(images.estimateUsageBytes())}',
              reading: BoxReading.ofText,
            ),
          ),
        WorkProperty(
          label: huiText('Custom item catalog'),
          tip: huiText(
            'Run /gloss item export on your server, then import '
            'plugins/Gloss/custom-items.json here. The server is still '
            'the only thing that can confirm an id.',
          ),
          control: DialogLine(
            wraps: true,
            children: <Widget>[
              StyledBox.text(
                items.isEmpty ? huiText('None') : customItemsLine(items),
              ),
              Button.outline(
                label: huiText('Import'),
                size: ButtonSize.sm,
                onPressed: () => _inWorkspace(session, session.dialogs.import),
              ),
              if (items.isNotEmpty)
                Button.outline(
                  label: huiText('Forget'),
                  size: ButtonSize.sm,
                  onPressed: () => forgetCustomItems(session),
                ),
            ],
          ),
        ),
        StyledBox(
          styles: const <BoxStyle>[_end],
          children: <Widget>[
            Button.outline(
              label: huiText('Erase all local data'),
              size: ButtonSize.sm,
              onPressed: () => unawaited(_erase(session)),
            ),
          ],
        ),
      ],
    );
  }

  /// Settings opens on Start too, where no workspace is open to import into.
  static void _inWorkspace(EditorSession session, void Function() then) =>
      session.open == null ? unawaited(session.openLocalAnd(then)) : then();

  static Future<void> _erase(EditorSession session) async {
    final String here = countsLine(
      documents: session.local?.docs.length ?? 0,
      images: session.localImages?.images.length,
    );
    final int servers = session.servers.servers.length;
    final bool erases = await session.dialogs.ask(
      title: huiText('Erase everything?'),
      message: servers == 0
          ? '$here.'
          : huiPlural(
              'settings.erase_servers',
              servers,
              oneEnglish:
                  '{browser}, {count} server workspace and its pairing.',
              otherEnglish:
                  '{browser}, {count} server workspaces and their pairings.',
              arguments: <String, Object?>{'browser': here},
            ),
      confirmLabel: huiText('Erase'),
      destructive: true,
      other: huiText('Export first'),
      onOther: () => unawaited(
        session.openLocalAnd(() => session.dialogs.export(whole: true)),
      ),
    );
    if (!erases) return;
    session.ui.closeAll();
    final LocalDataResetResult result = await session.eraseEverything();
    if (result.success) {
      session.messages.done(result.message);
    } else {
      session.messages.problem(result.message);
    }
  }
}
