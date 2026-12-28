import 'package:gloss_editor/host/editor_host.dart';
import 'package:gloss_editor/l10n/hui_locale_loader.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:gloss_editor/services/editor_sync_binding.dart';
import 'package:gloss_editor/services/server/transport.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/state/workspace_repository.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:test/test.dart';

import 'support/memory_host.dart';

void main() {
  test('should be the storage of the editor', () {
    final MemoryHost host = MemoryHost();
    expect(StorageService.write('gloss.theme', 'light'), isTrue);
    expect(host.storage.values['gloss.theme'], 'light');
    expect(host.local.read('gloss.theme'), 'light');
    expect(host.session.read('gloss.theme'), isNull);
  });

  test('should tell what another tab wrote', () async {
    final MemoryHost host = MemoryHost();
    final List<String?> changed = <String?>[];
    host.local.changes.listen(changed.add);
    host
      ..otherTab('gloss.theme', 'light')
      ..otherTab('gloss.servers', '[]');
    await Future<void>.delayed(Duration.zero);
    expect(changed, <String>['gloss.theme', 'gloss.servers']);
    expect(host.local.read('gloss.servers'), '[]');
  });

  test('should keep a workspace in its storage', () async {
    final MemoryHost host = MemoryHost();
    final WorkspaceRepository workspaces = host.openWorkspaces();
    expect(await workspaces.write('gloss.workspace.v2', '{}'), isTrue);
    expect(await workspaces.read('gloss.workspace.v2'), '{}');
  });

  test('should keep what is known of a server under its old names', () {
    final MemoryStorage storage = MemoryStorage();
    final EditorSyncBindingStore bindings = EditorSyncBindingStore.kept(
      storage,
    );
    storage.values['gloss.sync.0011223344556677'] = 'x';
    bindings.clear('0011223344556677');
    expect(
      storage.values.keys.where((String key) => key.startsWith('gloss.sync.')),
      isEmpty,
    );
  });

  test('should act like the browser when a test asks for it', () async {
    final MemoryHost host = MemoryHost();
    final List<String> heard = <String>[];
    final void Function() endExit = host.page.onExit(() => heard.add('exit'));
    host.page.onWake(() => heard.add('wake'));
    host.page.onPreference(() => heard.add('dark ${host.page.prefersDark}'));
    host
      ..exit()
      ..wake()
      ..page.prefer(dark: true);
    endExit();
    host.page.onClose(() => heard.add('close'));
    host
      ..exit()
      ..close();
    expect(heard, <String>['exit', 'wake', 'dark true', 'close']);
  });

  test('should reach no server unless the test brings one', () async {
    await expectLater(
      MemoryHost().connect(ConnectionPath.relay, 'wss://x/app', ''),
      throwsA(isA<TransportFailure>()),
    );
  });

  test('should read the languages the build ships', () async {
    final HuiLocaleController languages = HuiLocaleController.shipped(
      MemoryHost().files,
    );
    addTearDown(huiLocalizations.resetToEnglish);
    expect((await languages.activate('de_DE')).applied, isTrue);
    expect(huiText('Cancel'), 'Abbrechen');
  });

  test('should find every texture of the Minecraft pack', () async {
    final AppFiles files = MemoryHost().files;
    final WorldPackIndex index = await WorldPackIndex.read(files);
    expect(
      index.textures.keys,
      containsAll(<String>[
        WorldPackIndex.blocks,
        WorldPackIndex.items,
        'player',
        'player_cape',
        'zombie',
      ]),
    );
    for (final String path in index.textures.values) {
      expect(await files.read(path), isNotEmpty, reason: path);
    }
  });
}
