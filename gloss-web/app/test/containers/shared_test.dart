/// The kinds without a stage: strings, names, glyphs and behaviors.
library;

import 'package:gloss_editor/kinds/behavior/trigger_kind.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'containers_screen.dart';

void main() {
  group('strings', () {
    test('should_add_rename_and_delete_an_entry_with_undo', () async {
      final ScreenDriver screen = await openKind(WorkspaceDocKind.strings);
      final Object? before = screen.file('');
      await screen.type('Add', 'goodbye');
      await screen.key('Enter');
      expect(screen.file('entries.goodbye'), '');
      expect(screen.focusedName, 'goodbye');
      await screen.edit('goodbye', 'See you');
      expect(screen.file('entries.goodbye'), 'See you');

      await screen.press('Rename shop');
      await screen.type('Name', 'market');
      await screen.key('Enter');
      expect((screen.file('entries')! as Map<String, Object?>).keys, <String>[
        'welcome',
        'market',
        'goodbye',
      ]);
      await screen.press('Delete market');
      expect(screen.file('entries.market'), isNull);
      while (screen.store.canUndo) {
        await screen.undo();
      }
      expect(screen.file(''), before);
    });

    test('should_offer_one_way_to_take_an_entry_out', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.strings,
        json: <String, Object?>{
          'schemaVersion': 1,
          'locale': 'en_US',
          'entries': <String, Object?>{'goodbye': 'See you'},
        },
      );
      expect(screen.control('Delete goodbye'), isNotNull);
      expect(screen.control('Reset goodbye'), isNull);
    });

    test('should_refuse_a_key_that_is_there', () async {
      final ScreenDriver screen = await openKind(WorkspaceDocKind.strings);
      await screen.type('Add', 'shop');
      await screen.key('Enter');
      expect(screen.shows('shop is already here.'), isTrue);
      expect(screen.store.canUndo, isFalse);
    });
  });

  group('names', () {
    test('should_take_the_name_of_a_material_as_the_file_has_it', () async {
      final ScreenDriver screen = await openKind(WorkspaceDocKind.names);
      await screen.edit('stone', 'Rock');
      expect(screen.file('materials.stone'), 'Rock');
      expect(screen.file('materials.diamond'), 'Diamond');
      await screen.edit('the_nether', 'Hell');
      expect(screen.file('dimensions.the_nether'), 'Hell');
      expect(screen.file('entities'), isEmpty);
    });

    test('should_have_a_group_for_every_category', () async {
      final ScreenDriver screen = await openKind(WorkspaceDocKind.names);
      for (final String name in const <String>[
        'Materials',
        'Entities',
        'Worlds',
        'Game modes',
        'Dimensions',
        'Damage causes',
        'Effects',
        'Groups',
      ]) {
        expect(screen.shows(name), isTrue, reason: name);
      }
    });
  });

  group('glyphs', () {
    const Map<String, Object?> font = <String, Object?>{
      'schemaVersion': 1,
      'revision': 17,
      'namespace': 'trails',
      'font': 'icons',
      'unknown': 'kept',
      'glyphs': <Object?>[
        <String, Object?>{
          'id': 'coin',
          'image': 'coin.png',
          'height': 8,
          'ascent': 7,
          'frames': 1,
          'fallback': 'C',
          'extra': 3,
        },
      ],
      'overlays': <Object?>[
        <String, Object?>{
          'id': 'frame',
          'image': 'frame.png',
          'height': 8,
          'ascent': 7,
          'anchor': 'bottom',
        },
      ],
      'space': <String, Object?>{
        'enabled': true,
        'range': <Object?>[-16, 32],
      },
      'waypointStyles': <Object?>[
        <String, Object?>{
          'id': 'quest',
          'nearDistance': 8,
          'farDistance': 80,
          'sprites': <Object?>[
            <String, Object?>{'id': 'near', 'image': 'near.png'},
          ],
        },
      ],
    };

    test('should_keep_everything_else_when_a_glyph_is_renamed', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.glyph,
        json: font,
      );
      await screen.openPart(const PartRef('glyphs', 'coin'));
      await screen.focus('Id');
      await screen.type('Id', 'gold');
      await screen.key('Enter');
      expect(screen.file(''), <String, Object?>{
        ...font,
        'glyphs': <Object?>[
          <String, Object?>{
            ...(font['glyphs']! as List<Object?>).single!
                as Map<String, Object?>,
            'id': 'gold',
          },
        ],
      });
      expect(screen.session.ui.part, const PartRef('glyphs', 'gold'));
    });

    test('should_set_the_range_of_the_space_together', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.glyph,
        json: font,
      );
      await screen.edit('Minimum', '-20');
      expect(screen.file('space.range'), <Object?>[-20, 32]);
      await screen.edit('Maximum', '900');
      expect(screen.file('space.range'), <Object?>[-20, 32]);
    });

    test('should_add_a_glyph_an_overlay_and_a_style_with_their_ids', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.glyph,
        json: font,
      );
      await screen.add('glyphs');
      expect(screen.session.ui.part, const PartRef('glyphs', 'glyph-1'));
      await screen.add('overlays');
      expect(screen.file('overlays[1].anchor'), 'center');
      await screen.add('waypoint-styles');
      expect(screen.file('waypointStyles[1].sprites'), <Object?>[
        <String, Object?>{'id': 'sprite-1', 'image': ''},
      ]);
      await screen.press('Add sprite');
      expect(screen.file('waypointStyles[1].sprites[1].id'), 'sprite-2');
    });

    test('should_leave_the_width_to_the_picture_when_it_is_empty', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.glyph,
        json: font,
      );
      await screen.openPart(const PartRef('glyphs', 'coin'));
      await screen.edit('Width', '12');
      expect(screen.file('glyphs[0].width'), 12);
      await screen.edit('Width', '');
      expect(
        screen.file('glyphs[0]')! as Map<String, Object?>,
        isNot(contains('width')),
      );
    });
  });

  group('behaviors', () {
    Map<String, Object?> behavior(Map<String, Object?> trigger) =>
        <String, Object?>{
          'schemaVersion': 2,
          'revision': 19,
          'on': <Object?>[trigger],
          'state': <String, Object?>{
            'visits': <String, Object?>{
              'scope': 'player',
              'type': 'number',
              'default': 4,
            },
          },
        };
    const PartRef first = PartRef('triggers', '0');

    /// The rows of the group When, by their names.
    List<String> rows(ScreenDriver screen) {
      final OpenPart part = screen.tree.find(first)!;
      return <String>[
        for (final RowSpec row in part.page.groups.first.rows)
          if (row.shownWhen?.call(part.context) ?? true) row.label!.english,
      ];
    }

    test('should_lead_from_the_document_to_its_parts_and_add_one', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.behavior,
        json: behavior(<String, Object?>{'trigger': 'join', 'do': <Object?>[]}),
      );
      await screen.press('visits');
      expect(screen.session.ui.part, const PartRef('state', 'visits'));
      screen.page.run(() => screen.session.ui.openPart(PartRef.document));
      await screen.settle();
      await screen.press('Add trigger');
      expect(screen.session.ui.part, const PartRef('triggers', '1'));
    });

    test('should_show_only_what_a_trigger_accepts', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.behavior,
        json: behavior(<String, Object?>{
          'trigger': 'chat',
          'pattern': '^hello\$',
          'when': 'true',
          'permission': 'some.node',
          'note': 'kept',
          'do': <Object?>[],
        }),
      );
      await screen.openPart(first);
      const Map<TriggerKind, List<String>> own = <TriggerKind, List<String>>{
        TriggerKind.chat: <String>['Chat pattern'],
        TriggerKind.command: <String>['Command'],
        TriggerKind.blockBreak: <String>['Material'],
        TriggerKind.blockPlace: <String>['Material'],
        TriggerKind.pickup: <String>['Material'],
        TriggerKind.drop: <String>['Material'],
        TriggerKind.regionEnter: <String>['Region'],
        TriggerKind.regionLeave: <String>['Region'],
        TriggerKind.menuOpen: <String>['Menu'],
        TriggerKind.menuClose: <String>['Menu'],
        TriggerKind.menuClick: <String>['Menu', 'Component'],
        TriggerKind.inventoryClick: <String>['Inventory', 'Component'],
        TriggerKind.interval: <String>['Interval', 'Runs'],
        TriggerKind.emit: <String>['Name'],
      };
      for (final TriggerKind kind in TriggerKind.values) {
        await screen.choose('Trigger', kind.label.text);
        expect(screen.file('on[0].trigger'), kind.key);
        expect(rows(screen), <String>[
          'Trigger',
          ...?own[kind],
          'Condition',
          'Permission',
        ], reason: kind.key);
        expect(screen.file('on[0].when'), 'true');
        expect(screen.file('on[0].note'), 'kept');
      }
      expect(screen.file('on[0].pattern'), isNull);
      while (screen.store.canUndo) {
        await screen.undo();
      }
      expect(screen.file('on[0].pattern'), '^hello\$');
    });

    test('should_show_an_option_that_the_trigger_does_not_take', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.behavior,
        json: behavior(<String, Object?>{
          'trigger': 'join',
          'pattern': 'left over',
          'do': <Object?>[],
        }),
      );
      await screen.openPart(first);
      expect(rows(screen), contains('Chat pattern'));
      await screen.press('Reset Chat pattern');
      expect(
        screen.file('on[0]')! as Map<String, Object?>,
        isNot(contains('pattern')),
      );
    });

    test('should_change_the_default_with_the_type_of_a_state', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.behavior,
        json: behavior(<String, Object?>{'trigger': 'join', 'do': <Object?>[]}),
      );
      await screen.openPart(const PartRef('state', 'visits'));
      await screen.edit('Default', '7');
      expect(screen.file('state.visits.default'), 7);
      await screen.press('Boolean');
      expect(screen.file('state.visits.default'), isTrue);
      await screen.press('Text');
      await screen.edit('Default', 'many');
      await screen.press('Number');
      expect(screen.file('state.visits'), <String, Object?>{
        'scope': 'player',
        'type': 'number',
      });
      await screen.undo();
      expect(screen.file('state.visits.default'), 'many');
    });

    test('should_give_a_state_a_name_of_its_own', () async {
      final ScreenDriver screen = await openKind(
        WorkspaceDocKind.behavior,
        json: behavior(<String, Object?>{'trigger': 'join', 'do': <Object?>[]}),
      );
      await screen.add('state');
      expect(screen.session.ui.part, const PartRef('state', 'state1'));
      await screen.focus('Key');
      await screen.type('Key', 'Two words');
      await screen.key('Enter');
      expect(screen.file('state.state1'), isNotNull);
      await screen.type('Key', 'coins.daily');
      await screen.key('Enter');
      expect((screen.file('state')! as Map<String, Object?>).keys, <String>[
        'visits',
        'coins.daily',
      ]);
    });
  });
}
