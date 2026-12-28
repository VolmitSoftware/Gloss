import 'package:arcane_ui/arcane_ui.dart';

import '../../l10n/hui_localizations.dart';
import '../../state/notifier.dart';
import '../playback.dart';
import 'hud_mark.dart';
import 'hud_view.dart';
import 'parts/chat.dart';
import 'stage_field.dart';

/// The chat of a stage: what was said, and what is typed now.
///
/// It is open at first. Escape and a press beside it close it, and its lines
/// go as they do in the game; T and a press on its place open it again.
///
/// ```dart
/// final ChatRoom<String> room = ChatRoom<String>(playback, opening: ['Hi'],
///     onSend: (String text) => room.say(text));
/// HudStage(on: [room], over: room.field, onPress: room.press, onKey: room.key)
/// ```
final class ChatRoom<T extends Object> extends ChangeNotifier {
  ChatRoom(this.clock, {required List<T> opening, required this.onSend}) {
    final double now = clock.ticks;
    said = <ChatSaid<T>>[for (final T what in opening) ChatSaid<T>(what, now)];
  }

  final Playback clock;

  /// Somebody pressed Enter in the field.
  final void Function(String text) onSend;

  static const int _keeps = 10;

  /// The oldest one first.
  late List<ChatSaid<T>> said;

  bool _open = true;
  late final StageField _field = StageField(
    id: 'stage-chat',
    changed: notifyListeners,
    most: HudChat.letters,
  );

  bool get open => _open;

  /// Null while the chat is closed.
  HudTyped? get typed => _open ? _field.typed : null;

  /// Whether a line fades, or the caret blinks.
  bool get moves =>
      _field.focused ||
      !_open &&
          said.any(
            (ChatSaid<T> line) => clock.ticks < line.since + HudChat.ticks,
          );

  double ageOf(ChatSaid<T> line) => clock.ticks - line.since;

  void say(T what) {
    said = <ChatSaid<T>>[
      ...said.skip(said.length < _keeps ? 0 : said.length - _keeps + 1),
      ChatSaid<T>(what, clock.ticks),
    ];
    notifyListeners();
  }

  /// Puts [text] into the field, as the game does for a suggested command.
  void suggest(String text) {
    _field.put(text);
    show(focuses: true);
  }

  /// Puts [text] where the caret of the field is.
  void insert(String text) {
    _field.insert(text);
    show(focuses: true);
  }

  void show({bool focuses = false}) {
    if (_open && !focuses) return;
    if (focuses) _field.focus();
    _open = true;
    notifyListeners();
  }

  void hide() {
    if (!_open) return;
    _open = false;
    _field.leave();
    notifyListeners();
  }

  /// A press that is not on something in the chat.
  void press(HudPress press) {
    final HudSheet sheet = press.sheet;
    final bool there =
        press.x < HudChat.width + 12 &&
        press.y > sheet.height - HudChat.bottom - 10 * HudChat.line;
    if (there) {
      show(focuses: true);
    } else {
      hide();
    }
  }

  bool key(KeyPress press) {
    if (press.control || press.meta || press.alt) return false;
    if (press.key == BoxKey.escape && _open) {
      hide();
      return true;
    }
    if (press.place != 't' || _field.focused || press.typing) return false;
    show(focuses: true);
    return true;
  }

  /// The field of the chat, for the page.
  List<Widget> field(HudSheet sheet, double gui) => <Widget>[
    if (_open)
      for (final HudSpot spot in sheet.spots)
        if (spot.id == HudChat.field)
          _field.over(
            spot,
            gui,
            label: huiText('Message'),
            onSubmitted: _send,
            onKey: (KeyPress press) => press.key == BoxKey.escape && key(press),
          ),
  ];

  void _send() {
    final String text = _field.text;
    _field.put('');
    if (text.trim().isEmpty) return hide();
    onSend(text);
    notifyListeners();
  }
}

/// What was said, and the tick when it was.
final class ChatSaid<T extends Object> {
  const ChatSaid(this.what, this.since);

  final T what;
  final double since;
}
