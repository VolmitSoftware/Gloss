import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../doctype/unread_reason.dart';
import '../frame/dock_title.dart';
import '../frame/unread_file.dart';
import '../l10n/hui_localizations.dart';
import '../services/catalogs.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/watch.dart';
import '../state/editor_store.dart';
import 'part_menu.dart';
import 'part_tree.dart';
import 'property_table.dart';
import 'specs.dart';

/// The settings of the open part of the open document, in the dock or in the
/// middle.
class PropertyPage extends StatelessWidget {
  const PropertyPage({this.maxWidth, this.titled = false, super.key});

  /// Keeps the settings together in a wide middle.
  final double? maxWidth;

  /// Where nothing above says what this is, a page without a part menu has its
  /// name there.
  final bool titled;

  @override
  Widget build(BuildContext context) => WatchOpen<_Seen?>(
    pick: (EditorSession session, OpenWorkspace open) {
      final String? document = open.workspace.activeId;
      if (document == null || !open.store.hasActiveDocument) return null;
      return (
        document: document,
        part: session.ui.part,
        page: session.ui.partPage,
        revision: open.store.documentRevision,
        groups: session.ui.groupRevision,
        reveal: session.ui.reveal?.number ?? 0,
        advanced: session.advanced,
        locked: open.locked,
        catalogs: session.catalogs,
        images: open.images.revision,
        presets: open.store.presetFailure,
        unread: open.store.unread,
        view: open.store.view,
      );
    },
    builder: (BuildContext context, OpenWorkspace open, _Seen? seen) {
      final PartTree? parts = EditorScope.of(context).parts;
      if (seen == null || parts == null) return const SizedBox.shrink();
      if (seen.unread case final UnreadReason unread) return UnreadFile(unread);
      final OpenPart part = parts.resolve(seen.part);
      return StyledBox(
        styles: const <BoxStyle>[
          BoxStyle(
            display: BoxDisplay.flex,
            direction: FlexDirection.column,
            grow: 1,
            minWidth: Length.zero,
            minHeight: Length.zero,
          ),
        ],
        children: <Widget>[
          if (parts.groups.isNotEmpty || part.group != null)
            _PartHeader(parts, part, maxWidth)
          else if (titled)
            WorkBar.header(middle: DockTitle(huiText('Properties'))),
          if (seen.presets case final String failure) _Presets(failure),
          WorkFade(
            show: (seen.document, seen.page),
            fills: true,
            child: PropertyTable(
              part: part,
              parts: parts,
              maxWidth: maxWidth,
              // Everything a row reads beside its value.
              around: (seen.advanced, seen.locked, seen.catalogs, seen.images),
              key: ValueKey<String>('${seen.document}/${seen.page}'),
            ),
          ),
        ],
      );
    },
  );
}

typedef _Seen = ({
  String document,
  PartRef part,
  int page,
  int revision,
  int groups,
  int reveal,
  bool advanced,
  bool locked,
  HuiCatalogs catalogs,
  int images,
  String? presets,
  UnreadReason? unread,
  EditorView view,
});

/// The name of the part as a menu of all of them, and what can be done with
/// it.
class _PartHeader extends StatelessWidget {
  const _PartHeader(this.parts, this.part, this.maxWidth);

  final PartTree parts;
  final OpenPart part;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final PartGroup? group = part.group;
    final String name = group == null ? wholeName(parts) : part.line.name;
    final List<ArcaneMenuItem> menu = group == null
        ? const <ArcaneMenuItem>[]
        : partMenu(parts, part);
    return WorkBar.header(
      label: huiText('Part'),
      middle: StyledBox(
        styles: <BoxStyle>[
          const BoxStyle(
            display: BoxDisplay.flex,
            align: BoxAlign.center,
            columnGap: Length.px(4),
            grow: 1,
            minWidth: Length.zero,
          ),
          // The edges of the settings below, less the room inside the bar.
          if (maxWidth case final double width)
            BoxStyle(
              maxWidth: Length.px(width - 16),
              margin: const Insets.symmetric(horizontal: Length.auto),
            ),
        ],
        children: <Widget>[
          ArcaneDropdownMenu(
            trigger: Button.ghost(
              label: name,
              size: ButtonSize.sm,
              icon: ArcaneIcon.chevronDown(size: IconSize.sm),
              iconPosition: ButtonIconPosition.trailing,
              truncate: true,
            ),
            items: partsMenu(parts, part.ref),
          ),
          if (group != null)
            StyledBox.text(
              group.label.text,
              styles: <BoxStyle>[
                BoxStyle(
                  color: WorkColors.of(context).muted,
                  fontSize: const Length.rem(.75),
                  whiteSpace: WhiteSpace.nowrap,
                ),
              ],
            ),
          if (menu.isNotEmpty)
            StyledBox(
              styles: const <BoxStyle>[
                BoxStyle(shrink: 0, margin: Insets.only(start: Length.auto)),
              ],
              children: <Widget>[
                ArcaneDropdownMenu(
                  trigger: IconButton(
                    icon: ArcaneIcon.ellipsis(size: IconSize.sm),
                    size: ButtonSize.iconSm,
                    tooltip: huiText(
                      'What to do with {name}',
                      <String, Object?>{'name': name},
                    ),
                  ),
                  items: menu,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The preset that the document names cannot be read, so it is locked.
class _Presets extends StatelessWidget {
  const _Presets(this.failure);

  final String failure;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WorkNotices(<WorkNotice>[
      WorkNotice(
        id: 'presets',
        tone: WorkTone.problem,
        text: failure,
        actions: <WorkAction>[
          WorkAction(huiText('Open presets'), session.openPresets),
        ],
      ),
    ]);
  }
}
