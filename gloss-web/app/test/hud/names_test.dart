/// Every field says by its name which setting it is, also where the same row
/// stands on the page several times.
library;

import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

const List<String> _lines = <String>['&aOne', '&bTwo'];

const Map<WorkspaceDocKind, Map<String, Object?>> _documents =
    <WorkspaceDocKind, Map<String, Object?>>{
      WorkspaceDocKind.scoreboard: <String, Object?>{
        'schemaVersion': 2,
        'revision': 1,
        'show': true,
        'select': <String, Object?>{'priority': 0, 'when': 'true'},
        'presentation': <String, Object?>{
          'title': 'Server',
          'lines': _lines,
          'layout': <String, Object?>{
            'sections': <String, Object?>{
              'stats': <Object?>[
                <String, Object?>{'text': 'Kills', 'value': '1'},
                <String, Object?>{'text': 'Deaths', 'value': '2'},
              ],
            },
            'pages': <Object?>[
              <String, Object?>{
                'id': 'one',
                'lines': <Object?>[
                  <String, Object?>{'section': 'stats'},
                  <String, Object?>{'text': 'Rank', 'value': 'Guard'},
                ],
              },
            ],
          },
        },
      },
      WorkspaceDocKind.surface: <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'surface': 'bossbar',
        'select': <String, Object?>{'priority': 0, 'when': 'true'},
        'show': true,
        'presentation': <String, Object?>{'title': 'Raid'},
        'on': <Object?>[
          <String, Object?>{'trigger': 'interval', 'everyTicks': 20},
          <String, Object?>{
            'trigger': 'world_change',
            'worlds': <Object?>['world', 'world_nether'],
          },
        ],
      },
      WorkspaceDocKind.motd: <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'show': true,
        'entries': <Object?>[
          <String, Object?>{'lines': _lines, 'sample': _lines},
        ],
        'links': <Object?>[
          <String, Object?>{'type': 'website', 'url': 'https://example.net'},
          <String, Object?>{'label': 'Map', 'url': 'https://example.net/map'},
        ],
      },
      WorkspaceDocKind.tablist: <String, Object?>{
        'schemaVersion': 3,
        'revision': 1,
        'show': true,
        'layout': <String, Object?>{
          'enabled': true,
          'entries': 40,
          'slots': <Object?>[
            <String, Object?>{'column': 0, 'row': 0, 'text': 'One'},
            <String, Object?>{'column': 1, 'row': 0, 'text': 'Two'},
          ],
          'sections': <Object?>[
            <String, Object?>{
              'id': 'players',
              'column': 0,
              'row': 1,
              'columns': 2,
              'rows': 19,
              'sort': <Object?>[
                <String, Object?>{'by': 'subject.op'},
                <String, Object?>{'by': 'subject.name'},
              ],
            },
          ],
          'skins': <String, Object?>{
            'gold': <String, Object?>{'value': 'eyJ0ZXh0dXJlcyI6e319'},
          },
        },
      },
      WorkspaceDocKind.channel: <String, Object?>{
        'schemaVersion': 2,
        'revision': 1,
        'show': 'true',
        'channel': <String, Object?>{
          'name': 'global',
          'aliases': <Object?>['g', 'all'],
        },
        'format': '{{ message }}',
        'card': _lines,
        'filters': <Object?>[
          <String, Object?>{'match': 'one', 'replace': '1'},
          <String, Object?>{'match': 'two', 'replace': '2'},
        ],
      },
      WorkspaceDocKind.connections: <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'show': true,
        'join': <String, Object?>{
          'enabled': true,
          'show': true,
          'presentation': <String, Object?>{'text': 'Hello'},
        },
        'leave': <String, Object?>{
          'enabled': true,
          'show': true,
          'presentation': <String, Object?>{'text': 'Bye'},
        },
      },
    };

/// All parts of the document, with the ones inside of them.
List<PartRef> _all(PartTree parts) {
  final List<PartRef> all = <PartRef>[PartRef.document];
  void take(List<PartGroup> groups, OpenPart? within) {
    for (final PartGroup group in groups) {
      for (final OpenPart part in parts.entries(group, within: within)) {
        all.add(part.ref);
        take(group.below, part);
      }
    }
  }

  take(parts.groups, null);
  return all;
}

/// The names that two fields on the page have.
Set<String> _twice(ScreenDriver screen) {
  final Set<String> seen = <String>{};
  return <String>{
    for (final String role in const <String>[
      'textbox',
      'spinbutton',
      'combobox',
      'radiogroup',
      'switch',
    ])
      for (final PageFind field in screen.page.role(role).all)
        if (!seen.add('$role ${field.name}')) '$role ${field.name}',
  };
}

void main() {
  for (final MapEntry<WorkspaceDocKind, Map<String, Object?>> entry
      in _documents.entries) {
    test('no two fields of a ${entry.key.name} have the same name', () async {
      final ScreenDriver screen = await openHud(entry.key, entry.value);
      int looked = 0;
      for (final PartRef part in _all(screen.session.parts!)) {
        await screen.openPart(part);
        // Each group and each entry of a list once: a list has one entry open
        // at a time.
        final Set<String> pressed = <String>{};
        while (true) {
          expect(
            _twice(screen),
            isEmpty,
            reason: '$part\n${screen.page.outline}',
          );
          looked++;
          final PageFind? folded = screen.controls
              .where(
                (PageFind one) =>
                    one.semantics.expanded == false &&
                    one.semantics.popup == null &&
                    !pressed.contains(one.name),
              )
              .firstOrNull;
          if (folded == null) break;
          pressed.add(folded.name);
          folded.tap();
          await screen.settle();
        }
      }
      expect(looked, greaterThan(4));
    });
  }
}
