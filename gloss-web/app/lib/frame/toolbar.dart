import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../attention/connection_words.dart';
import '../commands/commands.dart';
import '../l10n/hui_localizations.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/pane_layout.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'app_menu.dart';
import 'places.dart';
import 'reading_order.dart';
import 'tool.dart';
import 'workspace_menu.dart';

/// The bar over everything. It stays when the place changes; only its tools do.
class Toolbar extends StatelessWidget {
  const Toolbar({super.key});

  /// The button that folds the side column has the focus again after Escape.
  static const String sideButton = 'side-button';

  /// The name of the workspace gives way first. The padding leaves room for
  /// the focus ring, which the bar would cut off.
  static const BoxStyle _workspace = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(4),
    minWidth: Length.zero,
    padding: Insets.all(Length.px(3)),
  );

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<bool>(
      on: <Listenable>[session],
      pick: () =>
          session.place == Place.editor || session.place == Place.opening,
      builder: (BuildContext context, bool working) => StyledBox(
        id: Places.toolbar,
        children: <Widget>[
          WorkBar(
            label: huiText('Toolbar'),
            start: <Widget>[
              // A phone has the start page in the menu of the workspace.
              if (working) ...const <Widget>[
                _SideButton(),
                WorkOnly.wide(child: _Brand(whole: false)),
                WorkOnly.wide(child: WorkDivider()),
              ] else
                const _Brand(whole: true),
            ],
            middle: working
                ? const StyledBox(
                    styles: <BoxStyle>[_workspace],
                    children: <Widget>[
                      WorkspaceMenu(),
                      WorkOnly.wide(child: _FileTools()),
                    ],
                  )
                : null,
            end: <Widget>[
              if (working) ...const <Widget>[
                _EditTools(),
                WorkOnly.wide(child: AppMenu()),
                WorkOnly.narrow(child: AppMenu(narrow: true)),
                _PublishButton(),
              ] else
                const AppMenu(),
            ],
          ),
        ],
      ),
    );
  }
}

/// The mark of Gloss, a link to the start page.
class _Brand extends StatelessWidget {
  const _Brand({required this.whole});

  /// The whole name of the editor, on the places without a workspace.
  final bool whole;

  static const BoxStyle _link = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.center,
    columnGap: Length.px(8),
    height: Length.px(28),
    padding: Insets.symmetric(horizontal: Length.px(6)),
    corners: BoxCorners.all(Length.px(4)),
    decoration: TextDecoration.none,
    whiteSpace: WhiteSpace.nowrap,
    weight: 600,
    shrink: 0,
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final Widget name = StyledBox.text(whole ? 'Gloss Editor' : 'Gloss');
    return StyledBox(
      tag: BoxTag.a,
      href: '#/',
      semantics: BoxSemantics(
        label: whole ? 'Gloss Editor' : 'Gloss, ${huiText('Start page')}',
      ),
      styles: <BoxStyle>[
        _link,
        BoxStyle(
          color: c.ink,
          on: <BoxOn>[
            BoxOn(BoxWhen.hovered, BoxStyle(background: c.hover)),
            const BoxOn(BoxWhen.coarsePointer, BoxStyle(height: Length.px(44))),
          ],
        ),
      ],
      children: <Widget>[
        const StyledImage(
          'assets/brand/favicon-32x32.png',
          alt: '',
          width: 18,
          height: 18,
          draggable: false,
          styles: <BoxStyle>[
            BoxStyle(width: Length.px(18), height: Length.px(18)),
          ],
        ),
        if (whole)
          name
        else
          WorkOnly.wide(width: PaneLayout.dockCoversBelow, child: name),
      ],
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<bool>(
      on: <Listenable>[session.ui],
      pick: () => session.ui.sideShown,
      builder: (BuildContext context, bool shown) => WorkToolButton(
        toolOf(
          session,
          'view.side',
          buttonId: Toolbar.sideButton,
          label: shown ? huiText('Hide library') : huiText('Show library'),
          icon: sideColumnIcon(session),
        ),
      ),
    );
  }
}

class _FileTools extends StatelessWidget {
  const _FileTools();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<bool>(
      on: <Listenable>[session],
      pick: () => session.open?.readOnly ?? true,
      builder: (BuildContext context, bool readOnly) {
        final String? off = readOnly ? huiText('Read only') : null;
        return StyledBox(
          styles: const <BoxStyle>[toolRow],
          children: <Widget>[
            const WorkDivider(),
            WorkToolButton(
              toolOf(
                session,
                'file.new',
                label: huiText('New document'),
                icon: ArcaneIcon.filePlus,
                off: off,
              ),
            ),
            WorkToolButton(
              toolOf(
                session,
                'file.import',
                label: huiText('Import'),
                icon: ArcaneIcon.fileInput,
                off: off,
              ),
            ),
            WorkToolButton(
              toolOf(
                session,
                'file.images',
                label: huiText('Images'),
                icon: ArcaneIcon.images,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Tools beside each other inside a bar.
const BoxStyle toolRow = BoxStyle(
  display: BoxDisplay.flex,
  align: BoxAlign.center,
  columnGap: Length.px(4),
  shrink: 0,
);

class _EditTools extends StatelessWidget {
  const _EditTools();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return WatchOpen<(String?, String?)>(
      pick: (EditorSession session, OpenWorkspace open) => (
        open.locked || !open.store.canUndo ? null : undoText(open.store),
        open.locked || !open.store.canRedo ? null : redoText(open.store),
      ),
      builder:
          (BuildContext context, OpenWorkspace _, (String?, String?) steps) {
            final WorkTool redo = toolOf(
              session,
              'edit.redo',
              label: steps.$2 ?? huiText('Redo'),
              icon: ArcaneIcon.redo2,
              off: steps.$2 == null ? huiText('Nothing to redo') : null,
            );
            return StyledBox(
              styles: const <BoxStyle>[toolRow],
              children: <Widget>[
                WorkToolButton(
                  toolOf(
                    session,
                    'search.open',
                    buttonId: 'search-button',
                    label: huiText('Search'),
                    icon: ArcaneIcon.search,
                  ),
                ),
                WorkToolButton(
                  toolOf(
                    session,
                    'edit.undo',
                    label: steps.$1 ?? huiText('Undo'),
                    icon: ArcaneIcon.undo2,
                    off: steps.$1 == null ? huiText('Nothing to undo') : null,
                  ),
                ),
                WorkOnly.wide(child: WorkToolButton(redo)),
              ],
            );
          },
    );
  }
}

class _PublishButton extends StatelessWidget {
  const _PublishButton();

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<PublishOffer?>(
      on: <Listenable>[session.attention],
      pick: () => session.attention.publish,
      builder: (BuildContext context, PublishOffer? offer) {
        if (offer == null) return const SizedBox.shrink();
        WorkTool tool({IconData? icon}) => WorkTool(
          offer.label,
          icon: icon,
          count: offer.count,
          main: icon == null,
          disabledBecause:
              offer.reason ?? (offer.running ? huiText('Publishing') : null),
          onPressed: () => unawaited(session.publish()),
        );
        return StyledBox(
          styles: const <BoxStyle>[toolRow],
          children: <Widget>[
            WorkOnly.wide(child: WorkToolButton(tool())),
            WorkOnly.narrow(
              child: WorkToolButton(tool(icon: ArcaneIcon.cloudUpload)),
            ),
          ],
        );
      },
    );
  }
}

/// How far a publish is, on the edge of the bar.
class PublishLine extends StatelessWidget {
  const PublishLine({super.key});

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    return Watch<double?>(
      on: <Listenable>[session.attention],
      pick: () => session.attention.publish?.share,
      builder: (BuildContext context, double? share) => share == null
          ? const SizedBox.shrink()
          : WorkProgress(huiText('Publishing'), share: share),
    );
  }
}
