import 'package:arcane_ui/arcane_ui.dart';

import '../../../logic/dialog_form.dart';
import '../hud_mark.dart';
import '../hud_text.dart';
import '../hud_view.dart';
import '../parts/dialog.dart';
import '../stage_field.dart';
import 'open_screen.dart';
import 'screen_run.dart';

/// A `dialog` action. Gloss writes its texts when it opens.
final class OpenDialog extends OpenScreen {
  OpenDialog(super.run, this.form) : super(ticks: form.timeoutTicks) {
    for (final DialogInput input in form.inputs) {
      _answers.add(switch (input) {
        final DialogTyped text => StageField(
          id: 'stage-dialog-${_answers.length}',
          changed: run.changed,
          most: text.most,
          takes: text.fits,
          text: text.initial,
        ),
        DialogCheck(:final bool initial) => initial,
        DialogChoice(:final int first) => first,
        DialogNumber(:final double first) => first,
      });
    }
  }

  final DialogForm form;

  /// For each input: its field, whether it is ticked, the option that is
  /// chosen, or where its handle stands.
  final List<Object> _answers = <Object>[];

  late final HudLine _title = run.read(form.title);
  late final List<HudMessage> _body = <HudMessage>[
    for (final (:String text, :int width) in form.body)
      HudMessage(run.read(text), width: width),
  ];
  late final List<HudLine> _labels = <HudLine>[
    for (final DialogInput input in form.inputs) run.read(input.label),
  ];
  late final List<HudButton> _buttons = <HudButton>[
    for (final (int index, DialogButton button) in form.buttons.indexed)
      _button('$_buttonName$index', button),
  ];
  late final HudButton? _exit = switch (form.exit) {
    final DialogButton button => _button(_exitName, button),
    null => null,
  };

  static const String _inputName = 'dialog-input-',
      _buttonName = 'dialog-button-',
      _exitName = 'dialog-exit';

  HudButton _button(String id, DialogButton button) => HudButton(
    run.read(button.label),
    width: button.width,
    id: id,
    tooltip: switch (button.tooltip) {
      final String tooltip => run.read(tooltip),
      null => null,
    },
  );

  int _scroll = 0;

  @override
  HudDialog get window {
    final bool many = form.kind == DialogKind.multiAction;
    return HudDialog(
      _title,
      body: <HudControl>[
        ..._body,
        for (int i = 0; i < form.inputs.length; i++) _control(i),
        if (many) HudGrid(_buttons, columns: form.columns),
      ],
      buttons: many ? <HudButton>[?_exit] : _buttons,
      scroll: _scroll,
    );
  }

  HudControl _control(int index) {
    final String id = '$_inputName$index';
    final HudLine label = _labels[index];
    return switch (form.inputs[index]) {
      final DialogTyped text => HudField(
        id,
        (_answers[index] as StageField).typed,
        width: text.width,
        height: text.height,
        label: text.labelVisible ? label : null,
      ),
      DialogCheck() => HudCheck(id, label, on: _answers[index] as bool),
      final DialogChoice choice => HudButton(
        _optionOf(choice, label, _answers[index] as int),
        width: choice.width,
        id: id,
      ),
      final DialogNumber number => HudSlider(
        id,
        _numberOf(number, label, _answers[index] as double),
        width: number.width,
        share: _answers[index] as double,
      ),
    };
  }

  HudLine _optionOf(DialogChoice choice, HudLine label, int chosen) {
    final HudLine option = choice.options.isEmpty
        ? HudLine.empty
        : run.read(choice.options[chosen].label);
    return choice.labelVisible
        ? label.followedBy(HudLine.plain(': ')).followedBy(option)
        : option;
  }

  /// Stands for the label, which has colours of its own.
  static const String _name = '\uFFFC';

  static HudLine _numberOf(DialogNumber number, HudLine label, double share) {
    HudLine line = HudLine.empty;
    for (final (int index, String part)
        in number.labelAt(share, name: _name).split(_name).indexed) {
      if (index > 0) line = line.followedBy(label);
      line = line.followedBy(HudLine.plain(part));
    }
    return line;
  }

  // --- answers --------------------------------------------------------------------

  Map<String, Object> get _values => <String, Object>{
    for (final (int index, DialogInput input) in form.inputs.indexed)
      'input.${input.key}': switch (input) {
        DialogTyped() => (_answers[index] as StageField).text,
        DialogChoice(:final List<({String id, String label})> options) =>
          options.isEmpty ? '' : options[_answers[index] as int].id,
        DialogNumber() => input.at(_answers[index] as double),
        DialogCheck() => _answers[index],
      },
  };

  void _answer(DialogButton button) =>
      run.answer(ScreenAnswer(button.actions, _values));

  static int? _numbered(String name, Object? id) =>
      id is String && id.startsWith(name)
      ? int.tryParse(id.substring(name.length))
      : null;

  @override
  void press(HudPress press) {
    if (press.id == _exitName) return _answer(form.exit!);
    if (_numbered(_buttonName, press.id) case final int index) {
      return _answer(form.buttons[index]);
    }
    _slides = null;
    if (_numbered(_inputName, press.id) case final int index) {
      switch (form.inputs[index]) {
        case DialogCheck():
          _answers[index] = !(_answers[index] as bool);
        case DialogChoice(:final List<({String id, String label})> options)
            when options.isNotEmpty:
          _answers[index] =
              ((_answers[index] as int) + (press.shift ? -1 : 1)) %
              options.length;
        case DialogNumber():
          _slides = (index, press.spot!.x, press.spot!.width);
          return drag(press);
        default:
          return;
      }
      run.changed();
    }
  }

  /// The slider under the button of the pointer, and its place.
  (int, int, int)? _slides;

  @override
  void drag(HudPress press) {
    if (_slides case (final int index, final int left, final int width)) {
      _answers[index] = HudSlider.shareAt(press.x, left, width);
      run.changed();
    }
  }

  /// `ScrollableLayout` goes 10 for a step of the wheel, a finger as it moves.
  @override
  void scroll(HudPress press, double way) {
    final int most = window.scrollsOn(press.sheet);
    final int next = (_scroll + way.round()).clamp(0, most);
    if (next == _scroll) return;
    _scroll = next;
    run.changed();
  }

  @override
  List<Widget> over(HudSheet sheet, double gui) => <Widget>[
    for (final HudSpot spot in sheet.spots)
      if (_numbered(_inputName, spot.id) case final int index)
        if (form.inputs[index] case final DialogTyped text)
          (_answers[index] as StageField).over(
            spot,
            gui,
            label: _labels[index].plain,
            multiline: text.height != null,
            inset: 4,
            onKey: run.key,
          ),
  ];

  @override
  void leave() {
    if (!form.escape) return;
    switch (form.cancel) {
      case final DialogButton button:
        _answer(button);
      case null:
        run.close();
    }
  }

  @override
  void expire() =>
      run.answer(ScreenAnswer(form.onTimeout, const <String, Object>{}));
}
