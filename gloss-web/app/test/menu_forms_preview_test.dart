import 'dart:convert';

import 'package:gloss_editor/logic/canvas_scene.dart';
import 'package:gloss_editor/logic/menu_component_expansion.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:test/test.dart';

CanvasScene _scene(HuiMenu menu) => buildCanvasScene(
  menu: menu,
  uiScale: 2,
  trueRender: true,
  togglePreview: (String id) => true,
  textCache: McTextCache(),
);

void main() {
  test('list layout honors page, cap, flow and authoring identity without changing exported data', () {
    final HuiMenu menu = HuiMenu(
      components: <HuiComponent>[
        HuiComponent(
          'stock',
          Vec3(1, 2, 0),
          HuiListData(
            variable: 'entry',
            source: "['Oak', 'Birch', 'Spruce', 'Cherry']",
            pageSize: 3,
            flow: <String, Object?>{
              'columns': 2,
              'spacingX': 1.5,
              'spacingY': 0.75,
            },
            template: HuiDecorationData(HuiTextIcon('&a{{entry}}')),
          ),
        ),
      ],
    );
    final String before = jsonEncode(menu.toJson());
    final List<ExpandedMenuComponent> expanded = expandMenuComponents(
      menu.components,
      maxListEntries: 2,
    );
    expect(
      expanded.map((ExpandedMenuComponent value) => value.component.id),
      <String>['stock[0]', 'stock[1]'],
    );
    expect(expanded.last.component.offset.x, 2.5);
    final CanvasScene scene = _scene(menu);
    expect(scene.items.length, 3);
    expect(
      scene.items.map((CanvasItem item) => item.text!.plainLines.single),
      <String>['Oak', 'Birch', 'Spruce'],
    );
    expect(scene.items.last.anchor.y, 2.5);
    expect(
      scene.items.every((CanvasItem value) => value.selectionId == 'stock'),
      isTrue,
    );
    expect(jsonEncode(menu.toJson()), before);
  });

  test('tabs draw independent labels at centered offsets and retain authoring selection', () {
    final HuiMenu menu = HuiMenu(
      components: <HuiComponent>[
        HuiComponent(
          'pages',
          Vec3.zero(),
          HuiTabsData(
            variable: 'page',
            spacing: 2,
            tabs: <HuiTab>[
              HuiTab(id: 'shop', label: '&aShop'),
              HuiTab(id: 'help', label: '&bHelp'),
            ],
          ),
        ),
      ],
    );
    final CanvasScene scene = _scene(menu);
    expect(scene.items.map((CanvasItem value) => value.id), <String>[
      'pages#0',
      'pages#1',
    ]);
    expect(scene.items.map((CanvasItem value) => value.anchor.x), <double>[
      -2,
      2,
    ]);
    expect(
      scene.items.map((CanvasItem value) => value.text!.plainLines.single),
      <String>['Shop', 'Help'],
    );
    expect(scene.items.every((CanvasItem value) => value.clickable), isTrue);
    expect(scene.byId('pages'), isNotNull);
  });
}
