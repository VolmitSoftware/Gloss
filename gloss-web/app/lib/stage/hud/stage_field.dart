import 'dart:async';

import 'package:arcane_ui/arcane_ui.dart';

import '../mc_text_view.dart';
import 'hud_mark.dart';
import 'parts/chat.dart' show HudTyped;

/// The real field over one that is drawn on the player's screen. It takes the
/// keys, and its own letters are not seen.
final class StageField {
  StageField({
    required this.id,
    required this.changed,
    this.takes,
    this.most,
    String text = '',
  }) : _typed = CaretText.atEnd(text);

  /// Of the box on the page.
  final String id;

  /// Something of [typed] is another.
  final void Function() changed;

  /// Whether the field takes a text. It keeps the one before otherwise.
  final bool Function(String text)? takes;

  /// How many letters there is room for. `EditBox.insertText` leaves out the
  /// rest of what comes in.
  final int? most;

  final CaretControl _control = CaretControl();
  CaretText _typed;
  bool _focused = false;

  String get text => _typed.text;
  bool get focused => _focused;

  HudTyped get typed => HudTyped(
    _typed.text,
    caret: _focused ? _typed.caret : null,
    anchor: _focused ? _typed.anchor : null,
  );

  void focus() => _control.focus();

  /// Puts [text] in place of everything.
  void put(String text) => _typed = CaretText.atEnd(text);

  /// Puts [text] where the caret is.
  void insert(String text) => _typed = _typed.insert(text);

  void leave() {
    _typed = CaretText.empty;
    _focused = false;
  }

  CaretText _taken(CaretText now) {
    final int over = now.text.length - (most ?? now.text.length);
    CaretText next = now;
    if (over > 0) {
      final CaretEdit edit = CaretEdit.between(
        _typed.text,
        now.text,
        caret: now.caret,
      );
      final int end = edit.start + edit.inserted.length;
      if (over > edit.inserted.length) return _typed;
      next = CaretText(
        now.text.replaceRange(end - over, end, ''),
        anchor: end - over,
        caret: end - over,
      );
    }
    return takes?.call(next.text) ?? true ? next : _typed;
  }

  void _changed(CaretText now) {
    final CaretText next = _typed = _taken(now);
    // The field on the page has the letters already.
    if (next.text != now.text) {
      Timer.run(() {
        if (_typed == next) _control.edit(next);
      });
    }
    changed();
  }

  /// The field over [spot], for a screen with [gui] pixels in one of the game.
  Widget over(
    HudSpot spot,
    double gui, {
    required String label,
    void Function()? onSubmitted,
    KeyHandler? onKey,
    bool centered = false,
    bool multiline = false,
    int inset = 2,
  }) => CaretField(
    key: ValueKey<String>(id),
    id: id,
    control: _control,
    text: _typed.text,
    multiline: multiline,
    semantics: BoxSemantics(label: label),
    onChanged: _changed,
    onCaret: (CaretText now, BoxArea? _) {
      if (now.text != _typed.text ||
          now.caret == _typed.caret && now.anchor == _typed.anchor) {
        return;
      }
      _typed = now;
      changed();
    },
    onFocus: (bool focused) {
      if (_focused == focused) return;
      _focused = focused;
      changed();
    },
    onSubmitted: onSubmitted == null ? null : (String _) => onSubmitted(),
    onKey: onKey,
    styles: <BoxStyle>[
      _over,
      BoxStyle(
        left: Length.px(spot.x * gui),
        top: Length.px(spot.y * gui),
        width: Length.px(spot.width * gui),
        height: Length.px(spot.height * gui),
        padding: Insets.symmetric(horizontal: Length.px(inset * gui)),
        fontSize: Length.px(McTextView.em * gui),
        leading: multiline ? 9 / McTextView.em : 1,
        whiteSpace: multiline ? WhiteSpace.preWrap : WhiteSpace.nowrap,
        textAlign: centered ? TextAlign.center : null,
      ),
    ],
  );

  static const BoxStyle _over = BoxStyle(
    position: BoxPosition.absolute,
    color: Color(0x00000000),
    background: Color(0x00000000),
    fonts: McTextView.fonts,
  );
}
