import 'dart:async';

import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/app.dart';
import 'package:gloss_editor/dialogs/tour.dart' show tourSeenKey;
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_scope.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:test/test.dart';

import 'memory_host.dart';
import 'recording_brush.dart';

/// The whole editor in memory, used the way a person does: by the words on
/// the screen.
///
/// ```dart
/// final ScreenDriver screen = await ScreenDriver.open(host: await fixtureHost());
/// await screen.press('Properties');
/// await screen.edit('Scale', '2');
/// await screen.key('z', mod: true);
/// ```
///
/// What it has no word for is on [page]: hovering, dragging, files, the
/// clipboard, roles. It closes itself at the end of the test.
final class ScreenDriver {
  ScreenDriver._(this.host, this.page);

  /// Without a [host] the workspace is empty. [app] stands in the place of the
  /// whole editor, for a test of single rows. [slots] draw what only a browser
  /// can.
  static Future<ScreenDriver> open({
    MemoryHost? host,
    Widget Function(MemoryHost host) app = EditorApp.new,
    String address = '#/workspace',
    double width = 1440,
    double height = 900,
    EditorMode? mode = EditorMode.advanced,
    bool touch = false,
    bool tour = false,
    SlotRegistry<Widget>? slots,
  }) async {
    final MemoryHost memory = host ?? MemoryHost();
    if (mode != null) memory.storage.setItem(modeStorageKey, mode.name);
    // The first visit starts with the tour, which lies over everything.
    if (!tour) memory.storage.setItem(tourSeenKey, 'seen');
    memory.routes.write(Uri.parse(address.substring(1)), replace: true);
    final PageDriver page = PageDriver(
      app(memory),
      width: width,
      height: height,
      hovers: !touch,
      history: memory.routes,
      slots: slots,
    );
    final ScreenDriver screen = ScreenDriver._(memory, page);
    addTearDown(page.dispose);
    await screen.until(
      () => !const <Place>{
        Place.waiting,
        Place.opening,
      }.contains(screen.session.place),
      orElse: 'The editor never started.',
    );
    return screen;
  }

  final MemoryHost host;
  final PageDriver page;

  late final EditorSession session = page.widgets<EditorScope>().first.session;

  /// Waits for what was started to be on the screen. The clock of the page
  /// stands still meanwhile.
  Future<void> settle() async {
    for (int round = 0; round < 6; round++) {
      page.pump();
      await Future<void>.delayed(Duration.zero);
    }
    page.pump();
  }

  /// Lets [time] pass on the page.
  Future<void> wait(Duration time) {
    page.pump(time);
    return settle();
  }

  static const Duration _step = Duration(milliseconds: 50);

  /// Waits until [holds], at most as long as [within] on the clock of the
  /// page. That clock runs much faster than the one on the wall.
  Future<void> until(
    bool Function() holds, {
    String? orElse,
    Duration within = const Duration(seconds: 20),
  }) async {
    Duration passed = Duration.zero;
    while (true) {
      await settle();
      if (holds()) return;
      if (passed > within) {
        fail('${orElse ?? 'It never happened.'}\n${page.outline}');
      }
      page.pump(_step);
      passed += _step;
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  Future<void> resize(double width, [double? height]) {
    page.resize(width, height ?? page.window.height);
    return settle();
  }

  // --- what is there ------------------------------------------------------------

  static const Set<String> _roles = <String>{
    'button',
    'checkbox',
    'combobox',
    'link',
    'menuitem',
    'menuitemcheckbox',
    'menuitemradio',
    'option',
    'radio',
    'searchbox',
    'slider',
    'spinbutton',
    'switch',
    'tab',
    'textbox',
    'treeitem',
  };

  PageFind _controls({String? name, bool usable = false}) => page.found(
    name == null ? 'control' : 'control "$name"',
    () => page.searched.where(
      (node) =>
          node.spoken &&
          !node.isText &&
          _roles.contains(page.host.names.roleOf(node)) &&
          (name == null || page.host.names.nameOf(node) == name) &&
          (!usable ||
              !node.disabled &&
                  !node.tag.disabled &&
                  !node.tag.semantics.disabled &&
                  !node.tag.readOnly),
    ),
  );

  /// Every control in reach that can be used, in the order of the page. Behind
  /// an open dialog nothing is.
  List<PageFind> get controls => _controls(usable: true).all;

  /// The control called [name], or null. One that can be used comes first.
  PageFind? control(String name) =>
      _controls(name: name, usable: true).all.firstOrNull ??
      _controls(name: name).all.firstOrNull;

  bool enabled(String name) {
    if (control(name) == null) _missing(name);
    return _controls(name: name, usable: true).exists;
  }

  Never _missing(String name) => fail(
    'No control "$name". There are: '
    '${<String>{for (final PageFind one in _controls().all) one.name}.join(' | ')}',
  );

  PageFind _usable(String name) {
    if (!enabled(name)) fail('"$name" is off.');
    return control(name)!;
  }

  /// Whether the words, or a control or a picture of that name, are on the
  /// screen.
  bool shows(String words) =>
      page.text(RegExp(RegExp.escape(words))).exists ||
      _controls(name: words).exists ||
      <PageFind>[
        for (final String role in const <String>[
          'textbox',
          'searchbox',
          'spinbutton',
        ])
          ...page.role(role).all,
      ].any((PageFind field) => field.value.contains(words)) ||
      _pictures.any((_Picture picture) => picture.label == words);

  void expectText(String words) {
    if (shows(words)) return;
    fail('Nowhere on the page is "$words".\n${page.outline}');
  }

  /// How often a widget of the type was built since [forgetBuilds].
  int builds(Type widget) =>
      (page.builds.counts[widget] ?? 0) - (_before[widget] ?? 0);
  Map<Type, int> _before = const <Type, int>{};
  void forgetBuilds() => _before = page.builds.counts;

  String? get focusedName => page.focused.exists ? page.focused.name : null;

  /// The entries of the open menus.
  List<String> get menuItems => <String>[
    for (final PageFind item in page.menuItem().all) item.name,
  ];

  // --- what a person does -----------------------------------------------------------

  /// Presses a button, a row, a tab, a switch, or an entry of the open menu.
  Future<void> press(String name) {
    _usable(name).tap();
    return settle();
  }

  /// Types [value] into the field and leaves it.
  Future<void> edit(String name, String value) async {
    await type(name, value);
    return leave();
  }

  /// Types [value] in place of what was there, and stays in the field.
  Future<void> type(String name, String value) {
    _usable(name).edit(value);
    return settle();
  }

  /// Takes [option] of a choice called [name].
  Future<void> choose(String name, String option) {
    _usable(name).choose(option);
    return settle();
  }

  Future<void> focus(String name) {
    _usable(name).focus();
    return settle();
  }

  /// Gives the long list on the page its size. It scrolls to a row only where
  /// it knows that.
  Future<void> placeList(int rows) {
    final String list = <String>[
      for (final StyledBox box in page.widgets<StyledBox>())
        if (box.id case final String id
            when id.startsWith('work-rows-') && id.endsWith('-all'))
          id,
    ].single;
    final BoxArea area = BoxArea(0, 80, 300, 30.0 * rows);
    page.window
      ..place(list, area)
      ..place(list.substring(0, list.length - 4), area);
    return settle();
  }

  /// Takes the focus from what has it, without a press anywhere.
  Future<void> leave() {
    page.run(() => page.host.focus.give(null));
    return settle();
  }

  /// Presses a key by the name that a browser has for it: `k`, `F2`,
  /// `Escape`, `ArrowDown`.
  Future<void> key(
    String key, {
    bool mod = false,
    bool shift = false,
    bool alt = false,
  }) {
    page.press(
      <String>[
        if (mod) 'Mod',
        if (shift) 'Shift',
        if (alt) 'Alt',
        key,
      ].join('+'),
    );
    return settle();
  }

  // --- pictures -----------------------------------------------------------------------

  Iterable<_Picture> get _pictures => <_Picture>[
    for (final PlatformSlot<DrawnPicture> slot
        in page.widgets<PlatformSlot<DrawnPicture>>())
      (label: slot.data.label, input: slot.data.input),
    for (final PlatformSlot<WorldPicture> slot
        in page.widgets<PlatformSlot<WorldPicture>>())
      (label: slot.data.label, input: slot.data.input),
  ];

  /// What a stage takes from the pointer and the keys.
  StageInput input(String picture) => _pictures
      .firstWhere(
        (_Picture one) => one.label == picture,
        orElse: () => throw TestFailure(
          'No picture "$picture". There are: '
          '${_pictures.map((_Picture one) => one.label).join(' | ')}',
        ),
      )
      .input;

  /// Draws the picture, as the page does in every frame, and answers what was
  /// drawn. A stage learns its size this way.
  RecordingBrush paint(
    String picture, {
    double width = 800,
    double height = 600,
  }) {
    final RecordingBrush brush = RecordingBrush(width: width, height: height);
    for (final PlatformSlot<DrawnPicture> slot
        in page.widgets<PlatformSlot<DrawnPicture>>()) {
      if (slot.data.label != picture) continue;
      page.run(() => slot.data.paint(brush, width, height));
      return brush;
    }
    throw TestFailure('No picture "$picture"');
  }

  /// Presses on the picture at [from], moves to [to] and lets go.
  Future<void> drag(
    String picture,
    ({double x, double y}) from,
    ({double x, double y}) to, {
    bool shift = false,
    int button = 0,
    int presses = 1,
  }) async {
    StagePoint at(double part) => StagePoint(
      from.x + (to.x - from.x) * part,
      from.y + (to.y - from.y) * part,
      shift: shift,
      button: button,
      presses: presses,
    );
    page.run(() => input(picture).onPress?.call(at(0)));
    await settle();
    for (final double part in const <double>[.25, .5, .75, 1]) {
      page.run(() => input(picture).onMove?.call(at(part)));
      await settle();
    }
    page.run(() => input(picture).onRelease?.call(at(1)));
    return settle();
  }
}

typedef _Picture = ({String label, StageInput input});
