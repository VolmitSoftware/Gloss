import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';

import '../l10n/hui_localizations.dart';
import '../session/editor_mode.dart';
import '../session/editor_scope.dart';
import '../session/editor_session.dart';
import '../session/open_workspace.dart';
import '../session/theme.dart';
import '../session/watch.dart';
import '../state/notifier.dart';
import 'tool.dart';

/// How the editor looks and what helps with it: the one menu for that.
class AppMenu extends StatelessWidget {
  const AppMenu({this.narrow = false, super.key});

  /// Also has the tools that a narrow toolbar has no room for.
  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final EditorSession session = EditorScope.of(context);
    Object looks() => (
      session.mode,
      session.themeChoice,
      session.localeLoading,
      session.place,
    );
    if (!narrow) {
      return Watch<Object>(
        on: <Listenable>[session],
        pick: looks,
        builder: (BuildContext context, Object _) => _menu(context, session),
      );
    }
    return WatchOpen<Object>(
      pick: (EditorSession _, OpenWorkspace open) =>
          (looks(), open.readOnly, open.store.canRedo),
      builder: (BuildContext context, OpenWorkspace _, Object _) =>
          _menu(context, session),
      closed: _menu(context, session),
    );
  }

  Widget _menu(BuildContext context, EditorSession session) =>
      ArcaneDropdownMenu(
        alignment: DropdownAlignment.right,
        width: 240,
        trigger: Button.ghost(
          id: narrow ? 'more-menu' : 'app-menu',
          icon: (narrow ? ArcaneIcon.ellipsis : ArcaneIcon.slidersHorizontal)(
            size: IconSize.sm,
          ),
          size: ButtonSize.icon,
          semanticLabel: narrow ? huiText('More') : huiText('Menu'),
        ),
        items: <ArcaneMenuItem>[
          if (narrow && session.open != null) ..._tools(session),
          ...appMenuItems(context, session),
        ],
      );

  static List<ArcaneMenuItem> _tools(EditorSession session) => <ArcaneMenuItem>[
    for (final String id in const <String>[
      'file.new',
      'file.import',
      'file.images',
      'edit.redo',
    ])
      if (session.commands.find(id) case final command?) menuItemOf(command),
    const MenuItemSeparator(),
  ];
}

List<ArcaneMenuItem> appMenuItems(
  BuildContext context,
  EditorSession session,
) => <ArcaneMenuItem>[
  MenuItemLabel(label: huiText('Mode')),
  for (final EditorMode mode in EditorMode.values)
    MenuItemRadio(
      group: 'mode',
      value: mode.name,
      label: mode.label,
      selected: mode == session.mode,
      onChanged: (String _) => session.setMode(mode),
    ),
  MenuItemLabel(label: huiText('Appearance')),
  for (final ThemeChoice choice in ThemeChoice.values)
    MenuItemRadio(
      group: 'appearance',
      value: choice.name,
      label: choice.label,
      selected: choice == session.themeChoice,
      onChanged: (String _) => session.setTheme(choice),
    ),
  MenuItemSubmenu(
    label: huiText('Language'),
    backLabel: huiText('Back'),
    icon: ArcaneIcon.languages(size: IconSize.sm),
    children: <ArcaneMenuItem>[
      for (final HuiLocale locale in huiSupportedLocales)
        MenuItemRadio(
          group: 'language',
          value: locale.code,
          label: locale.nativeName,
          selected: locale.code == (session.localeLoading ?? session.locale),
          onChanged: (String _) => unawaited(session.setLocale(locale.code)),
        ),
    ],
  ),
  const MenuItemSeparator(),
  for (final String id in <String>[
    'help.settings',
    if (PageWindow.of(context).hovers) 'help.shortcuts',
    'help.tour',
    'help.help',
  ])
    if (session.commands.find(id) case final command?) menuItemOf(command),
];
