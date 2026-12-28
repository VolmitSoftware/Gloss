import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:mcp_link/mcp_link.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import '../support/test_link.dart';

const String _shop = 'menus/shop.json';
const String _sign = 'holograms/sign.json';

final TestDocuments _documents = <String, (WorkspaceDocKind, Json)>{
  'shop': fixture(WorkspaceDocKind.menu),
  'sign': fixture(WorkspaceDocKind.hologram),
  'greet': fixture(WorkspaceDocKind.behavior),
};

void main() {
  late ScreenDriver screen;

  Future<Json> open(Json arguments) => screen.call('open', arguments);

  group('in Advanced', () {
    setUp(
      () async => screen = await screenWith(_documents, access: Access.edit),
    );

    test('should tell what the person sees', () async {
      final Json views = await screen.call('views');
      expect(views, containsPair('shows', 'document'));
      expect(views, containsPair('document', _shop));
      expect(views, containsPair('mode', 'advanced'));
      expect(views['tabs'], containsAll(<String>['design', 'play', 'code']));
      expect(views, containsPair('tab', 'design'));
      expect(views, isNot(contains('dialogOpen')));
    });

    test('should open a document, a tab and a setting', () async {
      expect(
        await open(<String, Object?>{'path': _sign, 'tab': 'code'}),
        allOf(containsPair('document', _sign), containsPair('tab', 'code')),
      );
      expect(screen.session.open!.store.view, EditorView.code);
      final Json shown = await open(<String, Object?>{
        'path': _shop,
        'tab': 'design',
        'at': '/components/0/data',
      });
      expect(shown['part'], '/components/0');
      expect(screen.session.ui.reveal!.path.text, 'components[0].data');
    });

    test('should show the World and the lists', () async {
      expect(
        await open(<String, Object?>{'view': 'world', 'side': 'contents'}),
        allOf(containsPair('shows', 'world'), containsPair('side', 'contents')),
      );
      expect(screen.session.ui.inWorld, isTrue);
      expect(
        await open(<String, Object?>{'path': _sign}),
        containsPair('shows', 'document'),
      );
    });

    test('should say what is not there', () async {
      Future<String> refused(Json arguments) =>
          screen.refusal('open', arguments);
      expect(
        await refused(<String, Object?>{}),
        'Name a path, a view or a side.',
      );
      expect(
        await refused(<String, Object?>{'view': 'world', 'at': '/x'}),
        'at and tab go with path.',
      );
      expect(
        await refused(<String, Object?>{'side': 'changes'}),
        'This workspace has no server.',
      );
      expect(
        await refused(<String, Object?>{'path': _sign, 'tab': 'hat'}),
        '$_sign is open, but it has no tab hat. gloss_views lists them.',
      );
      expect(
        await refused(<String, Object?>{'path': _shop, 'at': '/hat'}),
        'Missing field hat.',
      );
    });

    test('should not come in between while a dialog is open', () async {
      screen.page.run(screen.session.dialogs.shortcuts);
      await screen.settle();
      expect(
        await screen.refusal('open', <String, Object?>{'path': _sign}),
        Refusal.busy.message,
      );
      expect(await screen.call('views'), containsPair('dialogOpen', true));
    });
  });

  test('should not open in Simple what only Advanced shows', () async {
    screen = await screenWith(
      _documents,
      access: Access.edit,
      mode: EditorMode.simple,
    );
    expect(
      await screen.refusal('open', <String, Object?>{
        'path': 'behaviors/greet.json',
      }),
      'Simple does not show behaviors/greet.json. Ask the person to switch to Advanced.',
    );
  });
}
