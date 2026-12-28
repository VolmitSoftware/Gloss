import 'package:arcane_ui/arcane_ui.dart' show ArcaneIcon, IconData, Widget;

import '../../commands/arrange.dart' show componentTypeLabel;
import '../../l10n/hui_localizations.dart';
import '../../model/model.dart';
import '../../property/json_path.dart';
import '../../property/property_context.dart';
import '../../property/specs.dart';
import '../../services/showcase_randomizer.dart';
import '../../session/open_workspace.dart';
import '../../state/editor_store.dart';
import '../../state/workspace.dart' show WorkspaceDocKind;
import 'component_grips.dart' show componentsOf;
import 'component_page.dart';
import 'depth_step.dart';
import 'menu_action_log.dart';
import 'menu_canvas.dart';
import 'menu_page.dart';
import 'menu_play.dart';
import 'named_actions.dart';
import 'several_page.dart';

/// A menu: components in the world, looks that have components of their own,
/// and named actions.
///
/// Contents lists the components of the open look, the same that the canvas
/// draws. What is selected on the canvas and what Properties shows follow each
/// other.
final class MenuSpec extends KindSpec {
  const MenuSpec();

  static const String components = 'components', several = 'several';

  @override
  WorkspaceDocKind get kind => WorkspaceDocKind.menu;

  @override
  PageSpec get page => menuPage;

  @override
  LookSpec get looks => menuLooks;

  @override
  List<PartGroup> get parts => const <PartGroup>[_components, namedActions];

  /// Components come first: they are what a menu is made of, and most menus
  /// have one look.
  @override
  List<PartGroup> get groups => <PartGroup>[
    _components,
    looks.group,
    namedActions,
  ];

  @override
  List<PartGroup> get unlisted => const <PartGroup>[_several];

  @override
  Widget stage(PropertyContext context) => MenuCanvas(context);

  @override
  Widget play(PropertyContext context) => MenuPlay(context);

  @override
  DockPage get playPage => menuActions;

  @override
  List<SampleRow> get sampleRows => const <SampleRow>[
    MenuPlay.dies,
    MenuPlay.teleports,
    MenuPlay.isPoor,
  ];

  @override
  void onOpen(OpenWorkspace workspace, PartRef part) {
    final EditorStore store = workspace.store;
    if (part.isDocument) {
      store
        ..openLook(null)
        ..select(null);
    } else if (part.group == menuLooks.id) {
      store
        ..openLook(part.key == LookSpec.defaultKey ? null : part.key)
        ..select(null);
    } else if (part.group == components) {
      // One that shares its id with another cannot be told from it.
      final bool known = store.lookComponents.any(
        (HuiComponent component) => component.id == part.key,
      );
      if (!known) {
        store.select(null);
      } else if (store.selectionIds.length != 1 ||
          store.selectedId != part.key) {
        store.select(part.key);
      }
    } else if (part.group != several) {
      store.select(null);
    }
  }

  @override
  PartRef? selected(OpenWorkspace workspace, PartRef open) {
    final EditorStore store = workspace.store;
    if (store.selectionIds.length > 1) return PartRef(several, _keyOf(store));
    if (store.selectedId case final String id) return PartRef(components, id);
    final bool gone =
        open.group == several ||
        open.group == components &&
            !_entries(store).any((PartEntry entry) => entry.key == open.key);
    final bool left =
        open.group == components &&
        store.lookComponents.any(
          (HuiComponent component) => component.id == open.key,
        );
    if (!gone && !left) return null;
    return switch (store.openLookId) {
      null => PartRef.document,
      final String look => PartRef(menuLooks.id, look),
    };
  }
}

/// The components of the open look, under their ids. One without an id of its
/// own is known by its place.
List<PartEntry> _entries(EditorStore store) {
  final JsonPath list = componentsOf(store);
  final Set<String> seen = <String>{};
  return <PartEntry>[
    for (final (int index, HuiComponent component)
        in store.lookComponents.indexed)
      (
        key: component.id.isNotEmpty && seen.add(component.id)
            ? component.id
            : '$index',
        path: list.at(index),
      ),
  ];
}

const PartGroup _components = PartGroup(
  id: MenuSpec.components,
  label: Words('Components'),
  list: JsonPath('components'),
  entries: _entriesOf,
  page: componentPage,
  line: _line,
  actions: <PartAction>[
    PartAction(
      Words('Randomize'),
      _randomize,
      icon: ArcaneIcon.dices,
      shownWhen: _canRandomize,
    ),
    PartAction(
      Words('Bring forward'),
      _forward,
      icon: ArcaneIcon.arrowUp,
      shownWhen: _hasOwnId,
    ),
    PartAction(
      Words('Send backward'),
      _backward,
      icon: ArcaneIcon.arrowDown,
      shownWhen: _hasOwnId,
    ),
    PartAction(
      Words('Bring to front'),
      _toFront,
      icon: ArcaneIcon.bringToFront,
      shownWhen: _hasOwnId,
    ),
    PartAction(
      Words('Send to back'),
      _toBack,
      icon: ArcaneIcon.sendToBack,
      shownWhen: _hasOwnId,
    ),
    PartAction(
      Words('Nearer'),
      _nearer,
      icon: ArcaneIcon.chevronUp,
      shownWhen: _hasOwnId,
    ),
    PartAction(
      Words('Deeper'),
      _deeper,
      icon: ArcaneIcon.chevronDown,
      shownWhen: _hasOwnId,
    ),
  ],
  add: <PartAdd>[
    PartAdd.by(Words('Button'), run: _button, icon: _buttonIcon),
    PartAdd.by(Words('Decoration'), run: _decoration, icon: _decorationIcon),
    PartAdd.by(Words('Toggle'), run: _toggle, icon: _toggleIcon),
    PartAdd.by(Words('List'), run: _list, icon: _listIcon),
    PartAdd.by(Words('Slider'), run: _slider, icon: _sliderIcon),
    PartAdd.by(Words('Text field'), run: _field, icon: _fieldIcon),
    PartAdd.by(Words('Tabs'), run: _tabs, icon: _tabsIcon),
  ],
);

List<PartEntry> _entriesOf(PropertyContext menu) =>
    _entries(menu.workspace.store);

String? _button(PropertyContext menu) => _add(menu, 'button');
String? _decoration(PropertyContext menu) => _add(menu, 'decoration');
String? _toggle(PropertyContext menu) => _add(menu, 'toggle');
String? _list(PropertyContext menu) => _add(menu, 'list');
String? _slider(PropertyContext menu) => _add(menu, 'slider');
String? _field(PropertyContext menu) => _add(menu, 'field');
String? _tabs(PropertyContext menu) => _add(menu, 'tabs');

String? _add(PropertyContext menu, String type) =>
    menu.workspace.store.addComponent(type);

const IconData _buttonIcon = ArcaneIcon.mousePointerClick,
    _decorationIcon = ArcaneIcon.image,
    _toggleIcon = ArcaneIcon.toggleLeft,
    _listIcon = ArcaneIcon.layoutList,
    _sliderIcon = ArcaneIcon.slidersHorizontal,
    _fieldIcon = ArcaneIcon.textCursorInput,
    _tabsIcon = ArcaneIcon.panelTop;

IconData _iconOf(String type) => switch (type) {
  'button' => _buttonIcon,
  'decoration' => _decorationIcon,
  'toggle' => _toggleIcon,
  'list' => _listIcon,
  'slider' => _sliderIcon,
  'field' => _fieldIcon,
  'tabs' => _tabsIcon,
  _ => ArcaneIcon.box,
};

PartLine _line(PropertyContext part) {
  final String type = componentType(part);
  return PartLine(
    partName(part),
    note: componentTypeLabel(type),
    icon: _iconOf(type),
    muted: part.value(const JsonPath('show')) == false,
  );
}

bool _hasOwnId(PropertyContext part) =>
    part.part.key == part.text(const JsonPath('id'));

bool _canRandomize(PropertyContext part) =>
    _hasOwnId(part) &&
    const <String>{
      'button',
      'decoration',
      'toggle',
    }.contains(componentType(part));

void _randomize(PropertyContext part) =>
    randomizeMenuComponent(part.workspace.store, part.part.key);

void _restack(PropertyContext part, DepthStep step) {
  part.workspace.store.select(part.part.key);
  step.run(part.session.commands.arrange!);
}

void _forward(PropertyContext part) => _restack(part, DepthStep.forward);
void _backward(PropertyContext part) => _restack(part, DepthStep.backward);
void _toFront(PropertyContext part) => _restack(part, DepthStep.toFront);
void _toBack(PropertyContext part) => _restack(part, DepthStep.toBack);
void _nearer(PropertyContext part) => _restack(part, DepthStep.nearer);
void _deeper(PropertyContext part) => _restack(part, DepthStep.deeper);

// --- several at once ------------------------------------------------------------------------

/// Another selection is another part, so that Properties starts again.
String _keyOf(EditorStore store) => <String>[
  for (final HuiComponent component in store.selectedComponents) component.id,
].join(' ');

const PartGroup _several = PartGroup(
  id: MenuSpec.several,
  label: Words('Selection'),
  list: JsonPath('components'),
  fixed: true,
  entries: _selection,
  page: _severalPage,
  line: _severalLine,
  jsonOf: _severalJson,
  actions: <PartAction>[
    PartAction(Words('Duplicate'), duplicateSelected, icon: ArcaneIcon.copy),
    PartAction(Words('Delete'), deleteSelected, icon: ArcaneIcon.trash2),
  ],
);

List<PartEntry> _selection(PropertyContext menu) {
  final EditorStore store = menu.workspace.store;
  return store.selectionIds.length < 2
      ? const <PartEntry>[]
      : <PartEntry>[(key: _keyOf(store), path: componentsOf(store))];
}

PageSpec _severalPage(PropertyContext part) => severalPage;

PartLine _severalLine(PropertyContext part) => PartLine(
  huiPlural(
    'import.components.count',
    part.workspace.store.selectionIds.length,
    oneEnglish: '{count} component',
    otherEnglish: '{count} components',
  ),
);

Object? _severalJson(PropertyContext part) => <Object?>[
  for (final HuiComponent component in part.workspace.store.selectedComponents)
    component.toJson(),
];
