/// Every field of every kind of the plugin changes a picture of the editor, or
/// `not_shown.dart` says why not. What the plugin gets anew fails here until
/// the editor shows it: the schemas of the plugin are what is read.
library;

import 'package:gloss_editor/kinds/kinds.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import 'not_shown.dart';
import 'plugin_fields.dart';
import 'schemas.dart';
import 'seen_fields.dart';
import 'situations.dart';

void main() {
  test('every schema of the plugin belongs to a kind', () {
    expect(schemas.keys.toSet(), PluginFields.files.toSet());
    expect(schemas.values.toSet(), WorkspaceDocKind.values.toSet());
  });

  test('every reason is for a field that there is', () {
    for (final MapEntry<String, WorkspaceDocKind> each in schemas.entries) {
      final Iterable<String> fields = PluginFields(each.key).byPath.keys;
      for (final String reason
          in notShown[each.value]?.keys ?? const <String>[]) {
        expect(
          fields.any(
            (String field) => field.startsWith(reason.split('=').first),
          ),
          isTrue,
          reason: '${each.value.name} has no $reason.',
        );
      }
    }
  });

  for (final MapEntry<String, WorkspaceDocKind> each in schemas.entries) {
    final WorkspaceDocKind kind = each.value;
    // presets_test.dart has those.
    if (kind == WorkspaceDocKind.presets) continue;
    test('${kind.name} shows every field', () async {
      final SeenFields editor = await SeenFields.open();
      final Set<String> unseen = await editor.unseen(
        kind,
        PluginFields(each.key),
        situationsOf(specOf(kind)),
        known: (String field) => whyNotShown(kind, field) != null,
      );
      expect(
        unseen.where((String field) => whyNotShown(kind, field) == null),
        isEmpty,
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
