part of '../editor_store.dart';

/// Steps that are a sentence of their own.
const Map<String, Words> _phrases = <String, Words>{
  'align bottom': Words('align bottom'),
  'align centered': Words('align centered'),
  'align left': Words('align left'),
  'align middle': Words('align middle'),
  'align right': Words('align right'),
  'align top': Words('align top'),
  'arrange': Words('Arrange'),
  'bring forward': Words('bring forward'),
  'bring to front': Words('bring to front'),
  'change by a program': Words('change by a program'),
  'distribute horizontally': Words('Distribute horizontally'),
  'distribute vertically': Words('Distribute vertically'),
  'duplicate selection': Words('duplicate selection'),
  'restore version': Words('Restore version'),
  'send back': Words('send back'),
  'send to back': Words('send to back'),
};

/// What a step names beside its verb. Anything else is a name out of the
/// document, or a label that is in the language of the page already.
const Map<String, Words> _things = <String, Words>{
  'action': Words('Action'),
  'anchor': Words('Anchor'),
  'animation': Words('animation'),
  'body text': Words('Body text'),
  'branch': Words('Branch'),
  'bubble style': Words('bubble style'),
  'button': Words('Button'),
  'cell': Words('Cell'),
  'chat channel': Words('chat channel'),
  'clip': Words('Clip'),
  'code': Words('Code'),
  'component': Words('Component'),
  'component type': Words('Component type'),
  'components': Words('Components'),
  'connection messages': Words('connection messages'),
  'container preview': Words('container preview'),
  'damage indicators': Words('Damage indicators'),
  'decoration': Words('Decoration'),
  'dialog button': Words('Button'),
  'dialog input': Words('Input'),
  'display style': Words('Display style'),
  'distance scale': Words('Distance scale'),
  'element': Words('Element'),
  'emoji': Words('emoji'),
  'entity': Words('Entity'),
  'entity overlays': Words('Entity overlays'),
  'event': Words('Event'),
  'filter': Words('Filter'),
  'frame': Words('Frame'),
  'frames': Words('Frames'),
  'hologram': Words('hologram'),
  'hover release sequence': Words('Hover and release'),
  'image': Words('Image'),
  'inventory': Words('inventory'),
  'key': Words('Key'),
  'keyframe': Words('Keyframe'),
  'label': Words('Label'),
  'line': Words('Line'),
  'link': Words('Link'),
  'list': Words('List'),
  'look': Words('Look'),
  'marker': Words('marker'),
  'menu': Words('menu'),
  'message': Words('Message'),
  'nameplate': Words('nameplate'),
  'nametag': Words('nametag'),
  'option': Words('Option'),
  'page': Words('Page'),
  'part': Words('Part'),
  'particle': Words('Particle'),
  'particle layer': Words('Particle layer'),
  'point': Words('Point'),
  'preset': Words('Preset'),
  'property map': Words('Property map'),
  'real drops': Words('real drops'),
  'relation': Words('Relation'),
  'scoreboard': Words('scoreboard'),
  'scope': Words('Scope'),
  'section': Words('Section'),
  'shape': Words('Shape'),
  'shimmer': Words('Shimmer'),
  'skin': Words('Skin'),
  'slot': Words('Slot'),
  'sort key': Words('Sort key'),
  'sprite': Words('Sprite'),
  'state': Words('State'),
  'surface': Words('surface'),
  'tablist': Words('tablist'),
  'target': Words('Target'),
  'template': Words('Template'),
  'toggle': Words('Toggle'),
  'track': Words('Track'),
  'track target': Words('Track target'),
  'trigger': Words('Trigger'),
  'type': Words('Type'),
  'variable': Words('Variable'),
  'world panel': Words('World panel'),
};

/// What Undo and Redo say about the step they take back.
extension StoreHistoryWords on EditorStore {
  String? get undoLabel => _said(_undo.undoLabel);

  String? get redoLabel => _said(_undo.redoLabel);

  static final RegExp _severalComponents = RegExp(
    r'^(delete|depth|move|nudge) (\d+) components$',
  );
  static final RegExp _hitbox = RegExp(r'^(move|link|detach) (.+) hitbox$');
  static final RegExp _copiedIcon = RegExp(
    r'^copy (true|false) icon to (true|false)$',
  );
  static final RegExp _verbAndThing = RegExp(
    r'^(add|change|delete|depth|duplicate|import|move|nudge|randomize|rename|'
    r'reset) (.+)$',
    dotAll: true,
  );

  static String? _said(String? step) {
    if (step == null) return null;
    if (_phrases[step] case final Words phrase) return _inSentence(phrase);
    if (_severalComponents.firstMatch(step) case final RegExpMatch several) {
      return _saidOfSeveral(several.group(1)!, int.parse(several.group(2)!));
    }
    if (_hitbox.firstMatch(step) case final RegExpMatch hitbox) {
      final Map<String, Object?> id = <String, Object?>{'id': hitbox.group(2)};
      return switch (hitbox.group(1)) {
        'link' => huiText('link {id} hitbox', id),
        'detach' => huiText('detach {id} hitbox', id),
        _ => huiText('move {id} hitbox', id),
      };
    }
    if (_copiedIcon.firstMatch(step) case final RegExpMatch copied) {
      return huiText('copy {from} icon to {to}', <String, Object?>{
        'from': _state(copied.group(1)!),
        'to': _state(copied.group(2)!),
      });
    }
    if (_verbAndThing.firstMatch(step) case final RegExpMatch named) {
      final String thing = _thing(named.group(2)!);
      final Map<String, Object?> id = <String, Object?>{'id': thing};
      return switch (named.group(1)) {
        'add' => huiText('add {type}', <String, Object?>{'type': thing}),
        'delete' => huiText('delete {id}', id),
        'depth' => huiText('change depth of {id}', id),
        'duplicate' => huiText('duplicate {id}', id),
        'import' => huiText('import {id}', id),
        'move' => huiText('move {id}', id),
        'nudge' => huiText('nudge {id}', id),
        'randomize' => huiText('randomize {id}', id),
        'rename' => huiText('rename {id}', id),
        'reset' => huiText('reset {id}', id),
        _ => huiText('change {id}', id),
      };
    }
    return step;
  }

  static String _saidOfSeveral(String verb, int count) => switch (verb) {
    'delete' => huiPlural(
      'history.delete-components',
      count,
      oneEnglish: 'delete {count} component',
      otherEnglish: 'delete {count} components',
    ),
    'depth' => huiPlural(
      'history.depth-components',
      count,
      oneEnglish: 'change depth of {count} component',
      otherEnglish: 'change depth of {count} components',
    ),
    'move' => huiPlural(
      'history.move-components',
      count,
      oneEnglish: 'move {count} component',
      otherEnglish: 'move {count} components',
    ),
    _ => huiPlural(
      'history.nudge-components',
      count,
      oneEnglish: 'nudge {count} component',
      otherEnglish: 'nudge {count} components',
    ),
  };

  static String _thing(String name) => switch (_things[name]) {
    final Words words => _inSentence(words),
    null => name,
  };

  /// Only German writes a noun with a capital letter in the middle.
  static String _inSentence(Words words) {
    final String text = words.text;
    return huiLocalizations.activeLocale == 'de_DE' || text.isEmpty
        ? text
        : '${text[0].toLowerCase()}${text.substring(1)}';
  }

  static String _state(String name) => name == 'true'
      ? huiTextKey('history.boolean.true', 'true')
      : huiTextKey('history.boolean.false', 'false');
}
