import 'dart:async';
import 'dart:collection';

import '../../model/model.dart' show HuiFieldData;
import '../../preview/action_log.dart';
import '../../session/open_workspace.dart';
import '../../state/notifier.dart';
import 'menu_run.dart';

/// A line of the list of what was done in Play.
sealed class PlayLine {
  const PlayLine();
}

/// Actions that ran at one tick.
sealed class PlayedActions extends PlayLine {
  PlayedActions(this.tick);

  /// Of the server clock.
  final double tick;
  final List<LoggedAction> _actions = <LoggedAction>[];
  late final List<LoggedAction> actions = UnmodifiableListView<LoggedAction>(
    _actions,
  );
}

/// A press on a component, and what ran with it.
final class PlayedPress extends PlayedActions {
  PlayedPress(MenuPressed press)
    : id = press.id,
      menu = press.menu,
      look = press.look,
      trigger = press.trigger,
      turnsOn = press.turnsOn,
      sets = press.sets,
      asks = press.part.item.component.data is HuiFieldData,
      super(press.tick);

  final String id, menu;

  /// Null for Default.
  final String? look;

  /// `left_click`, `shift_right_click`.
  final String trigger;
  final bool? turnsOn;
  final (String, Object)? sets;

  /// Whether it asks for a text, which sets a variable later.
  final bool asks;

  /// The component of the document. A tab and an entry of a list have their
  /// number behind its id.
  String get componentId => id.split(RegExp(r'[#\[]')).first;
}

/// What a press had put off.
final class PlayedLater extends PlayedActions {
  PlayedLater(super.tick, this.after);

  /// Ticks since the press.
  final double after;
}

/// The menu was opened again, because something changed that the game reads
/// when it opens one. Switches and values started over.
final class OpenedAgain extends PlayLine {
  const OpenedAgain();
}

/// What the presses in Play ran. It stays while another page or another
/// document is open.
final class PlayLog extends ChangeNotifier {
  /// The one of the open document.
  static PlayLog of(OpenWorkspace workspace) =>
      (_all[workspace] ??= <String, PlayLog>{}).putIfAbsent(
        workspace.store.workspace.activeId ?? '',
        PlayLog.new,
      );

  static final Expando<Map<String, PlayLog>> _all =
      Expando<Map<String, PlayLog>>('play');

  static const int capacity = 500;

  final List<PlayLine> _lines = <PlayLine>[];
  late final List<PlayLine> lines = UnmodifiableListView<PlayLine>(_lines);

  /// Lines that are gone because there were more than [capacity].
  int get dropped => _dropped;
  int _dropped = 0;

  /// Goes up with every change of the lines.
  int get revision => _revision;
  int _revision = 0;

  /// Whether the list stays at its end while lines come.
  bool get staysAtEnd => _staysAtEnd;
  bool _staysAtEnd = true;
  set staysAtEnd(bool value) {
    if (value == _staysAtEnd) return;
    _staysAtEnd = value;
    notifyListeners();
  }

  /// The variables of the menu now: `session.tab`, `state.coins`.
  Map<String, Object> get values => _values;
  Map<String, Object> _values = const <String, Object>{};
  void follow(Map<String, Object> values) {
    if (values.length == _values.length &&
        values.entries.every(
          (MapEntry<String, Object> it) => _values[it.key] == it.value,
        )) {
      return;
    }
    _values = Map<String, Object>.of(values);
    _changed();
  }

  PlayedPress? _press;

  void pressed(MenuPressed press) => _add(_press = PlayedPress(press));

  /// What ran at [tick] belongs to the press of that tick, or came later.
  void ran(LoggedAction action, double tick) {
    final PlayLine? last = _lines.lastOrNull;
    final PlayedActions line;
    if (last is PlayedActions && last.tick == tick) {
      line = last;
    } else {
      line = PlayedLater(tick, tick - (_press?.tick ?? tick));
      _lines.add(line);
    }
    line._actions.add(action);
    _changed();
  }

  /// Says it once, however often the menu opened since the last press.
  void openedAgain() {
    if (_lines.isEmpty || _lines.last is OpenedAgain) return;
    _add(const OpenedAgain());
  }

  void clear() {
    if (_lines.isEmpty && _dropped == 0) return;
    _lines.clear();
    _press = null;
    _dropped = 0;
    _staysAtEnd = true;
    _changed();
  }

  void _add(PlayLine line) {
    _lines.add(line);
    _changed();
  }

  void _changed() {
    final int over = _lines.length - capacity;
    if (over > 0) {
      _lines.removeRange(0, over);
      _dropped += over;
    }
    _revision++;
    if (_tells) return;
    _tells = true;
    // A menu can open again while the stage is being built.
    scheduleMicrotask(() {
      _tells = false;
      notifyListeners();
    });
  }

  bool _tells = false;
}
