import 'package:arcane_ui/arcane_ui.dart';
import 'package:arcane_ui/workbench.dart';

import '../../frame/code_letters.dart';
import '../../l10n/hui_localizations.dart';
import '../../logic/number_value.dart' show formatNumber;
import '../../logic/preview_expr.dart' show previewStringify;
import '../../model/model.dart';
import '../../preview/action_log.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../session/document_view.dart';
import '../../session/watch.dart';
import '../../state/editor_store.dart';
import '../../state/notifier.dart';
import 'menu_log.dart';
import 'menu_spec.dart';

/// The page beside Play of a menu and of a panel.
const DockPage menuActions = DockPage(
  'actions',
  Words('Actions'),
  MenuActionLog.new,
  icon: ArcaneIcon.listOrdered,
  tools: MenuActionLogTools.new,
);

/// What the presses in Play ran, the newest at the end.
class MenuActionLog extends StatefulWidget {
  const MenuActionLog(this.context, {super.key});

  final PropertyContext context;

  @override
  State<MenuActionLog> createState() => _MenuActionLogState();
}

class _MenuActionLogState extends State<MenuActionLog> {
  static const String _box = 'menu-action-log';

  /// As far as this from its end the list still follows new lines.
  static const double _slack = 24;

  late final EditorStore _store = widget.context.workspace.store;
  late final PlayLog _log = PlayLog.of(widget.context.workspace);
  VoidCallback? _leave;

  @override
  void dispose() => _leave?.call();

  void _follow(PageWindow window) {
    final PageScroll? scroll = window.scrollOf(_box);
    if (scroll == null) return;
    _leave ??= scroll.follow(() {
      final PageScroll? now = mounted ? window.scrollOf(_box) : null;
      if (now != null) _log.staysAtEnd = now.maxY - now.y <= _slack;
    });
    if (_log.staysAtEnd) scroll.moveTo(y: scroll.maxY);
  }

  /// The components that can still be opened, by look and id.
  Set<(String?, String)> get _known => <(String?, String)>{
    for (final HuiComponent each in _store.menu.components) (null, each.id),
    for (final HuiMenuVariant look in _store.menu.variants)
      for (final HuiComponent each in look.components) (look.id, each.id),
  };

  @override
  Widget build(BuildContext context) => Watch<(int, bool, int)>(
    on: <Listenable>[_log, _store],
    pick: () => (_log.revision, _log.staysAtEnd, _store.documentRevision),
    builder: (BuildContext context, (int, bool, int) _) {
      final PageWindow window = PageWindow.of(context);
      window.afterBuild(() => _follow(window));
      final Set<(String?, String)> known = _known;
      final List<PlayLine> lines = _log.lines;
      return StyledBox(
        styles: const <BoxStyle>[_fills],
        children: <Widget>[
          if (_log.values.isNotEmpty) _Values(_log.values),
          WorkScroll(
            id: _box,
            child: lines.isEmpty
                ? WorkEmpty(
                    title: huiText('Nothing fired yet'),
                    icon: ArcaneIcon.mousePointerClick,
                  )
                : StyledBox(
                    semantics: BoxSemantics(
                      role: BoxRole.log,
                      label: huiText('Actions'),
                    ),
                    children: <Widget>[
                      if (_log.dropped > 0) _Dropped(_log.dropped),
                      for (final PlayLine line in lines) _line(line, known),
                    ],
                  ),
          ),
        ],
      );
    },
  );

  Widget _line(PlayLine line, Set<(String?, String)> known) {
    final (String?, String)? component = switch (line) {
      PlayedPress(:final String menu, :final String? look)
          when menu == _store.menuId =>
        (look, line.componentId),
      _ => null,
    };
    final bool opens = component != null && known.contains(component);
    return WorkMemo(
      key: ValueKey<PlayLine>(line),
      inputs: (line, line is PlayedActions ? line.actions.length : 0, opens),
      builder: () => switch (line) {
        PlayedActions() => _Played(
          line,
          onOpen: opens ? () => _open(component) : null,
        ),
        OpenedAgain() => const _Again(),
      },
    );
  }

  void _open((String?, String) component) {
    _store.openLook(component.$1);
    widget.context.session.editPart(PartRef(MenuSpec.components, component.$2));
  }

  static const BoxStyle _fills = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    grow: 1,
    minHeight: Length.zero,
    minWidth: Length.zero,
  );
}

/// Newest and Clear, in the header of the dock.
class MenuActionLogTools extends StatelessWidget {
  const MenuActionLogTools(this.context, {super.key});

  final PropertyContext context;

  @override
  Widget build(BuildContext context) {
    final PlayLog log = PlayLog.of(this.context.workspace);
    return Watch<(bool, bool)>(
      on: <Listenable>[log],
      pick: () => (log.lines.isEmpty, log.staysAtEnd),
      builder: (BuildContext context, (bool, bool) seen) => StyledBox(
        styles: const <BoxStyle>[
          BoxStyle(display: BoxDisplay.flex, columnGap: Length.px(2)),
        ],
        children: <Widget>[
          if (!seen.$1 && !seen.$2)
            IconButton(
              icon: ArcaneIcon.arrowDownToLine(size: IconSize.sm),
              size: ButtonSize.iconSm,
              tooltip: huiText('Newest'),
              onPressed: () => log.staysAtEnd = true,
            ),
          IconButton(
            icon: ArcaneIcon.trash2(size: IconSize.sm),
            size: ButtonSize.iconSm,
            tooltip: huiText('Clear'),
            disabled: seen.$1,
            onPressed: log.clear,
          ),
        ],
      ),
    );
  }
}

class _Dropped extends StatelessWidget {
  const _Dropped(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => _Quiet(
    huiPlural(
      'play.log.dropped',
      count,
      oneEnglish: '{count} older entry is gone',
      otherEnglish: '{count} older entries are gone',
    ),
  );
}

String _written(Object? value) => switch (value) {
  null => '',
  String() || double() || bool() => previewStringify(value),
  _ => '$value',
};

/// The variables of the menu as they are now.
class _Values extends StatelessWidget {
  const _Values(this.values);

  final Map<String, Object> values;

  static const BoxStyle _all = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    columnGap: Length.px(14),
    rowGap: Length.px(2),
    padding: Insets.symmetric(
      horizontal: Length.px(12),
      vertical: Length.px(7),
    ),
    fontSize: Length.rem(.75),
    leading: 1.4,
    maxHeight: Length.px(120),
    overflowY: BoxOverflow.auto,
  );
  static const BoxStyle _one = BoxStyle(
    display: BoxDisplay.flex,
    columnGap: Length.px(6),
    minWidth: Length.zero,
    wordBreaking: WordBreaking.anywhere,
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox(
      semantics: BoxSemantics(role: BoxRole.group, label: huiText('Variables')),
      styles: <BoxStyle>[
        _all,
        BoxStyle(border: BoxLines.only(bottom: BoxLine(1, c.divider))),
      ],
      children: <Widget>[
        for (final MapEntry<String, Object> each in values.entries)
          StyledBox(
            styles: <BoxStyle>[codeLetters(context), _one],
            children: <Widget>[
              StyledBox.text(
                each.key,
                styles: <BoxStyle>[BoxStyle(color: c.muted)],
              ),
              StyledBox.text(_written(each.value)),
            ],
          ),
      ],
    );
  }
}

class _Again extends StatelessWidget {
  const _Again();

  @override
  Widget build(BuildContext context) =>
      _Quiet(huiText('Opened again after a change'));
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    return StyledBox.text(
      text,
      styles: <BoxStyle>[
        const BoxStyle(
          padding: Insets.symmetric(
            horizontal: Length.px(12),
            vertical: Length.px(6),
          ),
          fontSize: Length.rem(.75),
        ),
        BoxStyle(
          color: c.muted,
          border: BoxLines.only(bottom: BoxLine(1, c.divider)),
        ),
      ],
    );
  }
}

/// One press, or what came later: the component, how it was pressed, and each
/// action.
class _Played extends StatelessWidget {
  const _Played(this.line, {this.onOpen});

  final PlayedActions line;
  final VoidCallback? onOpen;

  static const BoxStyle _row = BoxStyle(
    display: BoxDisplay.flex,
    direction: FlexDirection.column,
    rowGap: Length.px(3),
    padding: Insets.symmetric(
      horizontal: Length.px(12),
      vertical: Length.px(7),
    ),
    fontSize: Length.rem(.75),
    leading: 1.4,
    minWidth: Length.zero,
  );
  static const BoxStyle _head = BoxStyle(
    display: BoxDisplay.flex,
    align: BoxAlign.baseline,
    columnGap: Length.px(8),
    minWidth: Length.zero,
  );
  static const BoxStyle _name = BoxStyle(
    weight: 600,
    minWidth: Length.zero,
    wordBreaking: WordBreaking.anywhere,
  );
  static const BoxStyle _grows = BoxStyle(grow: 1, minWidth: Length.zero);

  List<Widget> _title(BoxStyle quiet, BoxStyle letters) => switch (line) {
    PlayedPress(
      :final String id,
      :final String trigger,
      :final bool? turnsOn,
    ) =>
      <Widget>[
        StyledBox.text(id, styles: const <BoxStyle>[_name]),
        StyledBox.text(
          <String>[
            if (turnsOn != null)
              turnsOn ? huiText('toggle → true') : huiText('toggle → false'),
            actionClickTriggerLabel(trigger),
          ].join(' · '),
          styles: <BoxStyle>[_grows, quiet],
        ),
      ],
    PlayedLater(:final double after) => <Widget>[
      StyledBox.text(
        '+${formatNumber(after.round() / 20)} s',
        styles: <BoxStyle>[letters, quiet],
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final BoxStyle quiet = BoxStyle(color: c.muted);
    final (String, Object)? sets = switch (line) {
      PlayedPress(:final (String, Object)? sets) => sets,
      _ => null,
    };
    final bool isEmpty = switch (line) {
      PlayedPress(:final bool asks) =>
        line.actions.isEmpty && sets == null && !asks,
      _ => false,
    };
    return StyledBox(
      onTap: onOpen,
      styles: <BoxStyle>[
        _row,
        BoxStyle(
          border: BoxLines.only(bottom: BoxLine(1, c.divider)),
          cursor: onOpen == null ? null : BoxCursor.pointer,
          on: <BoxOn>[
            if (onOpen != null)
              BoxOn(BoxWhen.hovered, BoxStyle(background: c.hover)),
          ],
        ),
      ],
      children: <Widget>[
        StyledBox(
          styles: const <BoxStyle>[_head],
          children: _title(quiet, codeLetters(context)),
        ),
        if (sets != null) _Ran(LoggedValue('session.${sets.$1}', sets.$2)),
        if (isEmpty)
          StyledBox.text(huiText('No actions'), styles: <BoxStyle>[quiet])
        else
          for (final LoggedAction action in line.actions) _Ran(action),
      ],
    );
  }
}

/// What one action did: the verb, its text, and what is worth knowing about
/// it.
class _Ran extends StatelessWidget {
  const _Ran(this.action);

  final LoggedAction action;

  static String _number(double value) =>
      value.isFinite && value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : '$value';

  ({String verb, String code, List<String> notes, List<String> warnings})
  get _said {
    ({String verb, String code, List<String> notes, List<String> warnings})
    says(
      String verb,
      String code, {
      List<String> notes = const <String>[],
      List<String> warnings = const <String>[],
    }) => (verb: verb, code: code, notes: notes, warnings: warnings);

    return switch (action) {
      final LoggedCommand command => says(
        huiText('run'),
        '/${command.command}',
        notes: <String>[if (command.asPlayer) huiText('as player')],
        warnings: <String>[
          if (command.asConsole) huiText('as console'),
          if (command.rawSource.isNotEmpty && !command.sourceRecognized)
            huiText('source "{source}"', <String, Object?>{
              'source': command.rawSource,
            }),
        ],
      ),
      final LoggedSound sound => says(
        huiText('play'),
        sound.key,
        notes: <String>[
          huiText(
            '{category} · volume {volume} · pitch {pitch}',
            <String, Object?>{
              'category': sound.categoryMissing ? 'master' : sound.category,
              'volume': _number(sound.volume),
              'pitch': _number(sound.pitch),
            },
          ),
          if (sound.categoryMissing) huiText('source defaulted'),
        ],
        warnings: <String>[if (sound.inaudible) huiText('inaudible')],
      ),
      final LoggedMessage message => says(
        huiText('message player'),
        message.message,
        warnings: <String>[
          if (message.hasStrippedInteractions) huiText('interactions stripped'),
        ],
      ),
      LoggedTeleport(action: final HuiTeleportAction place) => says(
        huiText('teleport'),
        '${place.world} ${_number(place.x)} ${_number(place.y)} '
        '${_number(place.z)}',
        notes: <String>[
          huiText('yaw {yaw} · pitch {pitch}', <String, Object?>{
            'yaw': _number(place.yaw),
            'pitch': _number(place.pitch),
          }),
        ],
      ),
      LoggedConnect(:final String server) => says(
        huiText('connect'),
        server,
        notes: <String>[huiText('via proxy')],
      ),
      LoggedNavigation(:final String mode, :final String target) => says(
        huiText('navigate'),
        target.isEmpty ? mode : '$mode $target',
      ),
      LoggedValue(:final String name, :final Object? value) => says(
        name,
        _written(value),
      ),
      LoggedRuntimeAction(:final String type, :final String detail) => says(
        type,
        detail,
      ),
      LoggedNothing(:final String type) => says(
        type,
        '',
        warnings: <String>[huiText('Nothing to run')],
      ),
    };
  }

  static const BoxStyle _line = BoxStyle(
    display: BoxDisplay.flex,
    wrap: true,
    align: BoxAlign.baseline,
    columnGap: Length.px(8),
    rowGap: Length.px(1),
    minWidth: Length.zero,
  );
  static const BoxStyle _code = BoxStyle(
    minWidth: Length.zero,
    wordBreaking: WordBreaking.anywhere,
    whiteSpace: WhiteSpace.preWrap,
  );

  @override
  Widget build(BuildContext context) {
    final WorkColors c = WorkColors.of(context);
    final (
      :String verb,
      :String code,
      :List<String> notes,
      :List<String> warnings,
    ) = _said;
    return StyledBox(
      styles: const <BoxStyle>[_line],
      children: <Widget>[
        StyledBox.text(verb, styles: <BoxStyle>[BoxStyle(color: c.muted)]),
        if (code.isNotEmpty)
          StyledBox.text(code, styles: <BoxStyle>[codeLetters(context), _code]),
        for (final String note in notes)
          StyledBox.text(note, styles: <BoxStyle>[BoxStyle(color: c.muted)]),
        for (final String warning in warnings)
          StyledBox.text(
            warning,
            styles: <BoxStyle>[BoxStyle(color: c.warning)],
          ),
      ],
    );
  }
}
