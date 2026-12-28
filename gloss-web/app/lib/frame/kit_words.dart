import 'package:arcane_ui/workbench.dart';

import '../l10n/hui_localizations.dart';

/// The words that the parts of Arcane UI say by themselves, in the language
/// of the page. A part that is not given them speaks English.
abstract final class KitWords {
  /// For `ToggleSwitch.states`.
  static (String, String) get onOff => (huiText('On'), huiText('Off'));

  /// For `WorkNotices.more`.
  static String more(int count) =>
      huiText('{count} more', <String, Object?>{'count': count});

  /// For `WorkRow.menuLabel`.
  static String menuOf(String name) =>
      huiText('More, {name}', <String, Object?>{'name': name});

  /// For `WorkRow.foldLabel`.
  static String contentsOf(String name) =>
      huiText('Contents, {name}', <String, Object?>{'name': name});

  /// For `WorkProperty.resetLabel`.
  static String resetOf(String name) =>
      huiText('Reset {name}', <String, Object?>{'name': name});

  /// For `ArcaneSonner.dismissLabel`.
  static String closeOf(String? message) => message == null
      ? huiText('Close')
      : huiText('Close message: {message}', <String, Object?>{
          'message': message,
        });

  /// For lists of rows that can be selected or moved.
  static WorkListWords get list => WorkListWords(
    select: (String name) =>
        huiText('Select {name}', <String, Object?>{'name': name}),
    selected: (String name) =>
        huiText('{name}, selected', <String, Object?>{'name': name}),
    count: (int count) => huiPlural(
      'kit.selected',
      count,
      oneEnglish: '{count} selected',
      otherEnglish: '{count} selected',
    ),
    moveUp: huiText('Move up'),
    moveDown: huiText('Move down'),
    moved: (String name, int place, int count) => huiText(
      '{name}, {place} of {count}',
      <String, Object?>{'name': name, 'place': place, 'count': count},
    ),
  );

  static WorkCodeWords get code => WorkCodeWords(
    leave: huiText('Press Escape and then Tab to leave the field'),
    find: huiText('Find'),
    next: huiText('Next'),
    previous: huiText('Previous'),
    close: huiText('Close'),
    nothing: huiText('Not found'),
    found: (int at, int count) =>
        huiText('{at} of {count}', <String, Object?>{'at': at, 'count': count}),
  );

  static WorkColorWords get color => WorkColorWords(
    pick: huiText('Choose a color'),
    area: huiText('Saturation and brightness'),
    hue: huiText('Hue'),
    alpha: huiText('Opacity'),
    code: huiText('Color code'),
    swatches: huiText('Colors'),
    place: (int saturation, int brightness) => huiText(
      'Saturation {saturation}%, brightness {brightness}%',
      <String, Object?>{'saturation': saturation, 'brightness': brightness},
    ),
    problem: ({required bool alpha}) => alpha
        ? huiText('Needs #RRGGBB or #AARRGGBB')
        : huiText('Needs #RRGGBB'),
  );

  /// What stands on the keys. The ids keep them apart from the same words
  /// elsewhere, such as the end of a range and the End key.
  static Map<String, String> get keys => <String, String>{
    'Ctrl': huiTextKey('key.control', 'Ctrl'),
    'Alt': huiTextKey('key.alt', 'Alt'),
    'Option': huiTextKey('key.option', 'Option'),
    'Shift': huiTextKey('key.shift', 'Shift'),
    'Cmd': huiTextKey('key.command', 'Cmd'),
    'Enter': huiTextKey('key.enter', 'Enter'),
    'Esc': huiTextKey('key.escape', 'Esc'),
    'Space': huiTextKey('key.space', 'Space'),
    'Tab': huiTextKey('key.tab', 'Tab'),
    'Delete': huiTextKey('key.delete', 'Delete'),
    'Backspace': huiTextKey('key.backspace', 'Backspace'),
    'Home': huiTextKey('key.home', 'Home'),
    'End': huiTextKey('key.end', 'End'),
    'Page Up': huiTextKey('key.page_up', 'Page Up'),
    'Page Down': huiTextKey('key.page_down', 'Page Down'),
    'Up': huiTextKey('key.up', 'Up'),
    'Down': huiTextKey('key.down', 'Down'),
    'Left': huiTextKey('key.left', 'Left'),
    'Right': huiTextKey('key.right', 'Right'),
  };
}
