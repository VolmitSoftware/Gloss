import 'package:arcane_ui/arcane_ui.dart' show RouteHistory;
import 'package:gloss_editor/host/editor_host.dart';
import 'package:gloss_editor/services/server/server_profiles.dart'
    show KeyValueStore;
import 'package:gloss_editor/services/server/transport.dart'
    show ConnectionPath, ServerTransport;
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/services/tab_lock.dart';
import 'package:gloss_editor/state/workspace_repository.dart';
import 'package:http/http.dart' as http;
import 'package:mcp_link/web.dart';

import 'app_files.dart';
import 'draw/pictures.dart';
import 'host/filters.dart';
import 'host/images.dart';
import 'host/page.dart';
import 'host/storage.dart';
import 'host/tab_lock.dart';
import 'host/transports.dart';
import 'host/workspaces.dart';
import 'page_history.dart';
import 'page_pictures.dart';
import 'world/world_textures.dart';

/// The editor in a browser. There is one per page.
final class BrowserHost implements EditorHost {
  BrowserHost() {
    StorageService.area = storage;
  }

  @override
  final AppFiles files = const BrowserFiles();
  @override
  final BrowserStorage storage = BrowserStorage.local;
  @override
  final KeyValueStore local = openLocalStore();
  @override
  final KeyValueStore session = openSessionStore();
  @override
  late final bool keepsStorage = storage.writes;
  @override
  final TabLock tabs = openTabLock();

  /// Links of this editor always had their place behind the `#`.
  @override
  final RouteHistory routes = PageHistory(behindHash: true);
  @override
  final HostPage page = BrowserPage();
  @override
  final HostImages images = const BrowserImages();
  @override
  late final BrowserPictures pictures = BrowserPictures(files);
  @override
  late final BrowserWorldPack world = BrowserWorldPack(files);
  @override
  final ChatFilters filters = const BrowserChatFilters();
  @override
  final BrowserLink link = BrowserLink('gloss');
  @override
  late final BrowserPagePictures pagePictures = BrowserPagePictures(
    world,
    pictures,
  );
  @override
  final http.Client web = http.Client();

  @override
  WorkspaceRepository openWorkspaces() => IndexedDbWorkspaceRepository();

  @override
  Future<ServerTransport> connect(
    ConnectionPath path,
    String url,
    String fingerprint,
  ) => openBrowserTransport(path, url, fingerprint);
}
