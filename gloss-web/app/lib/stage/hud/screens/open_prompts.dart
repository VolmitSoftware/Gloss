import 'package:arcane_ui/arcane_ui.dart';

import '../../../l10n/hui_localizations.dart';
import '../hud_mark.dart';
import '../hud_text.dart';
import '../hud_view.dart';
import '../parts/anvil.dart';
import '../parts/chat.dart';
import '../parts/sign.dart';
import '../parts/window.dart';
import '../stage_field.dart';
import 'open_screen.dart';
import 'screen_run.dart';

/// `PromptService.prompt`. The kinds without a title write what they ask for
/// into the chat.
OpenPrompt openPrompt(ScreenRun run, Map<String, Object?> action) {
  final OpenPrompt prompt = switch (action['kind']) {
    'anvil' => OpenAnvil(run, action),
    'chat' => OpenQuestion(run, action),
    _ => OpenSign(run, action),
  };
  final String label = prompt.label;
  if (prompt is! OpenAnvil && label.trim().isNotEmpty) {
    run.say(run.read(label), run.now);
  }
  return prompt;
}

/// A `prompt` action: the player answers with one text.
abstract class OpenPrompt extends OpenScreen {
  OpenPrompt(super.run, this.action)
    : super(
        ticks: switch (action['timeoutTicks']) {
          final num ticks when ticks.isFinite => ticks.toInt().clamp(1, 12000),
          _ => 600,
        },
      );

  final Map<String, Object?> action;

  String _written(String key) => switch (action[key]) {
    final String text => text,
    _ => '',
  };
  String get label => _written('label');
  String get initial => _written('initial');

  void answer(String text) => run.answer(
    ScreenAnswer(action['then'], <String, Object>{
      'input.value': text,
    }, variable: _written('var')),
  );

  @override
  void expire() => run.timedOut();
}

final class OpenAnvil extends OpenPrompt {
  OpenAnvil(super.run, super.action) {
    _field.focus();
  }

  /// `AnvilMenu.MAX_NAME_LENGTH`.
  static const int _most = 50;

  late final StageField _field = StageField(
    id: 'stage-anvil',
    changed: run.changed,
    most: _most,
    text: initial.length <= _most ? initial : initial.substring(0, _most),
  );

  late final HudLine _title = label.trim().isEmpty
      ? HudLine.plain(huiText('Repair & Name'), color: 0x404040)
      : run.read(label, color: 0x404040);

  static const String _paper = 'minecraft:paper';

  /// The client makes a new item only for another name than the paper has. One
  /// without letters takes the name away.
  HudWindow get _window {
    final String text = _field.text;
    final bool blank = text.trim().isEmpty;
    return HudAnvil(
      _title,
      _field.typed,
      paper: run.item(_paper, initial.isEmpty ? null : initial),
      result: blank || text != initial
          ? run.item(_paper, blank ? null : text)
          : null,
      items: run.items,
    );
  }

  @override
  HudWindow get window => _window;

  /// The server takes the press on the place of the result, with or without
  /// one there.
  @override
  void press(HudPress press) {
    press.id == HudAnvil.taken ? answer(_field.text) : _field.focus();
  }

  @override
  List<Widget> over(HudSheet sheet, double gui) => <Widget>[
    for (final HudSpot spot in sheet.spots)
      if (spot.id == HudAnvil.field)
        _field.over(spot, gui, label: _title.plain, onKey: run.key),
  ];

  @override
  void leave() => run.timedOut();
}

final class OpenSign extends OpenPrompt {
  OpenSign(super.run, super.action) {
    final List<String> lines = initial.split(
      RegExp(r'\r\n|[\n\r\u2028\u2029]'),
    );
    _fields = <StageField>[
      for (int i = 0; i < HudSign.count; i++)
        StageField(
          id: 'stage-sign-$i',
          changed: () {
            if (_fields[i].focused) _line = i;
            run.changed();
          },
          takes: (String text) => _takes(i, text),
          text: i < lines.length ? lines[i] : '',
        ),
    ];
    _fields.first.focus();
  }

  late final List<StageField> _fields;

  /// The line that is written. The keys go there wherever the pointer is.
  int _line = 0;

  void _go(int lines) {
    _line = (_line + lines) % _fields.length;
    _fields[_line].focus();
  }

  @override
  bool key(KeyPress press) {
    final int lines = switch (press.key) {
      BoxKey.arrowUp => -1,
      BoxKey.arrowDown => 1,
      _ => 0,
    };
    if (lines != 0) _go(lines);
    return lines != 0;
  }

  bool _takes(int line, String text) {
    final int width = run.widthOf(text);
    return width <= HudSign.most || width <= run.widthOf(_fields[line].text);
  }

  @override
  HudWindow get window =>
      HudSign(<HudTyped>[for (final StageField field in _fields) field.typed]);

  @override
  void press(HudPress press) {
    press.id == HudSign.done ? leave() : _fields[_line].focus();
  }

  @override
  List<Widget> over(HudSheet sheet, double gui) => <Widget>[
    for (final HudSpot spot in sheet.spots)
      for (final (int index, StageField field) in _fields.indexed)
        if (spot.id == HudSign.line(index))
          field.over(
            spot,
            gui,
            label: huiText('Line {number}', <String, Object?>{
              'number': index + 1,
            }),
            centered: true,
            inset: 0,
            onKey: run.key,
            onSubmitted: () => _go(1),
          ),
  ];

  /// `SignPrompt.join`. The client sends the lines however it is closed.
  @override
  void leave() => answer(
    _fields
        .map((StageField field) => field.text.trim())
        .where((String line) => line.isNotEmpty)
        .join(' '),
  );
}

/// The next message in chat is the answer.
final class OpenQuestion extends OpenPrompt {
  OpenQuestion(super.run, super.action) {
    if (initial.isNotEmpty) {
      run.say(HudLine(<HudRun>[HudRun(initial, tag: _suggestion)]), run.now);
    }
    _field.focus();
  }

  static const String _suggestion = 'chat-suggestion';

  late final StageField _field = StageField(
    id: 'stage-chat',
    changed: run.changed,
    most: HudChat.letters,
  );
  bool _shows = true;

  @override
  HudWindow? get window => null;
  @override
  HudTyped? get typed => _shows ? _field.typed : null;

  @override
  void press(HudPress press) {
    if (press.id == _suggestion) _field.put(initial);
    _shows = true;
    _field.focus();
    run.changed();
  }

  @override
  List<Widget> over(HudSheet sheet, double gui) => <Widget>[
    if (_shows)
      for (final HudSpot spot in sheet.spots)
        if (spot.id == HudChat.field)
          _field.over(
            spot,
            gui,
            label: huiText('Message'),
            onKey: run.key,
            onSubmitted: () {
              final String text = _field.text;
              text.trim().isEmpty ? leave() : answer(text);
            },
          ),
  ];

  /// The question waits on while the chat is closed.
  @override
  void leave() {
    _shows = false;
    _field.leave();
    run.changed();
  }

  @override
  bool key(KeyPress press) {
    if (_shows || press.place != 't' || press.typing) return false;
    _shows = true;
    _field.focus();
    run.changed();
    return true;
  }
}
