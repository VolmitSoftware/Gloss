import 'package:arcane_ui/arcane_ui.dart';

import '../../../kinds/inventory/chest_view.dart' show sampleItems;
import '../../../kinds/inventory/shown_item.dart';
import '../../../logic/dialog_form.dart';
import '../../../logic/mc_text.dart';
import '../../../services/catalogs.dart';
import '../../../session/editor_session.dart';
import '../../../state/notifier.dart';
import '../hud_mark.dart';
import '../hud_pack.dart';
import '../hud_state.dart';
import '../hud_text.dart';
import '../hud_view.dart';
import '../parts/chat.dart';
import '../parts/item.dart';
import '../stage_event.dart';
import 'open_book.dart';
import 'open_dialog.dart';
import 'open_prompts.dart';
import 'open_screen.dart';

/// Makes a line of a text of the document. Letters that have no colour of
/// their own get [color].
typedef HudReader = HudLine Function(String text, {int color});

/// What the player answered, and the list of actions that goes on with it.
final class ScreenAnswer {
  const ScreenAnswer(this.actions, this.values, {this.variable = ''});

  final Object? actions;

  /// `input.value` of a prompt, `input.` and the key for a dialog.
  final Map<String, Object> values;

  /// The variable of the session that keeps the answer of a prompt.
  final String variable;
}

/// The book, the prompt or the dialog that an action opened, until the player
/// has answered it.
///
/// ```dart
/// final ScreenRun screens = ScreenRun(session, read: read, say: live.say,
///     onAnswer: actions.follow);
/// screens.open(event);
/// HudStage(on: [screens], over: screens.over, onKey: screens.key,
///     draw: (GameText text) => HudDrawing((_) => screens.on(standing)), ...)
/// ```
final class ScreenRun extends ChangeNotifier {
  ScreenRun(
    this.session, {
    required this.read,
    required this.say,
    required this.onAnswer,
  });

  final EditorSession session;
  final HudReader read;
  final void Function(HudLine line, double tick) say;
  final void Function(ScreenAnswer answer, double tick) onAnswer;

  double get now => session.playback.ticks;
  HuiCatalogs get catalogs => session.catalogs;
  int widthOf(String text) =>
      HudPack.of(session.host).font?.widthOf(text) ?? text.length * 6;

  /// What the player has with him, for the windows that show it.
  List<HudItem?> get items => <HudItem?>[
    ...List<HudItem?>.filled(27, null),
    ...sampleItems(catalogs),
  ];
  HudItem item(String material, String? name) => HudItem(
    name ?? ShownItem(material).ownName,
    picture: ShownItem(material).texture(catalogs),
  );

  OpenScreen? _open;

  bool get isOpen => _open != null;

  /// Whether the world and its hotbar are behind a window.
  bool get hasWindow => _open?.window != null;

  /// Whether time still changes something.
  bool get moves => _open?.ticks != null;

  /// Puts what [event] brings in front of the player.
  void open(StageEvent event) {
    final OpenScreen? before = _open;
    if (event is PromptEvent && before is OpenQuestion) {
      return tell('&cYou already have an input waiting.');
    }
    _open = switch (event) {
      BookEvent(:final List<String> pages) => OpenBook(this, pages),
      PromptEvent(:final Map<String, Object?> action) => openPrompt(
        this,
        action,
      ),
      DialogEvent(:final Map<String, Object?> action) => OpenDialog(
        this,
        DialogForm.of(action),
      ),
      _ => before,
    };
    session.playback
      ..removeListener(_reach)
      ..addListener(_reach);
    notifyListeners();
  }

  void close() {
    if (_open == null) return;
    _open = null;
    session.playback.removeListener(_reach);
    notifyListeners();
  }

  void _reach() {
    if (_open case final OpenScreen open when open.late) open.expire();
  }

  @override
  void dispose() {
    session.playback.removeListener(_reach);
    super.dispose();
  }

  /// [standing] with what is open in front of it.
  HudState on(HudState standing) {
    final OpenScreen? open = _open;
    if (open == null) return standing;
    final HudTyped? typed = open.typed;
    return standing.copyWith(
      window: open.window,
      chat: typed == null
          ? null
          : HudChat(
              standing.chat?.lines ?? const <HudChatLine>[],
              typed: typed,
              tips: standing.chat?.tips ?? const <Object, List<HudLine>>{},
            ),
    );
  }

  void press(HudPress press) => _open?.press(press);
  void drag(HudPress press) => _open?.drag(press);
  void scroll(HudPress press, double way) => _open?.scroll(press, way);
  List<Widget> over(HudSheet sheet, double gui) =>
      _open?.over(sheet, gui) ?? const <Widget>[];

  bool key(KeyPress press) {
    final OpenScreen? open = _open;
    if (open == null || press.control || press.meta || press.alt) return false;
    if (press.key == BoxKey.escape) {
      open.leave();
      return true;
    }
    return open.key(press);
  }

  // --- for the screens ------------------------------------------------------------

  void changed() => notifyListeners();

  void answer(ScreenAnswer answer) {
    close();
    onAnswer(answer, now);
  }

  /// A message of Gloss itself.
  void tell(String text) =>
      say(read('&8[&dGloss&8]: $text', color: mcDefaultTextColor), now);

  void timedOut() {
    close();
    tell('&7Input timed out.');
  }
}
